//+------------------------------------------------------------------+
//| BLUEGATE_EA.mq5                                                 |
//| Execution only — reads GlobalVars from BLUEGATE_Indicator       |
//| Backtest mode: inline analysis via core modules                 |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.01"

#include <Trade\Trade.mqh>
#include <Trade\PositionInfo.mqh>
#include <Trade\OrderInfo.mqh>
#include "../core/PositionManager.mqh"
#include "../core/SwingStructure.mqh"
#include "../core/LiquiditySweep.mqh"
#include "../core/FVG.mqh"
#include "../core/MSS.mqh"
#include "../core/BreakerBlock.mqh"
#include "../core/CandleFilter.mqh"

//--- Inputs
input double InpRiskPercent      = 1.0;    // Risk % per trade
input double InpTPMultiplier     = 1.0;    // TP as multiple of SL distance (e.g. 0.5 = half-R)
input double InpATRMultiplier    = 1.0;    // ATR multiplier for SL buffer (pair-specific)
input string InpTradingMode      = "SWING";// SWING | INTRADAY | SYNTHETIC
input int    InpMinStrength      = 2;      // Min signal strength (1-3)
input int    InpMaxSpreadPoints  = 15;     // Max spread in points (15 = 1.5 pips)
input int    InpSwingExpiryHours = 4;      // Limit order expiry (Swing)
input int    InpIntradayExpiryHours = 2;   // Limit order expiry (Intraday)
input bool   InpSyntheticMode    = false;  // Disable session filter for synthetics
input int    InpLondonStartHour  = 7;      // London session start (GMT)
input int    InpLondonEndHour    = 10;     // London session end (GMT)
input int    InpNYStartHour      = 13;     // NY session start (GMT)
input int    InpNYEndHour        = 16;     // NY session end (GMT)
input int    InpMagicNumber      = 202500; // EA magic number
input string InpSignalPrefix     = "BG_";  // Signal GlobalVariable Prefix

//--- Objects
CTrade        g_trade;
CPositionInfo g_pos;
COrderInfo    g_order;

//--- State
ulong  g_lastSignalID = 0;
ulong  g_pendingTicket = 0;
string g_prefix;

//--- Custom DD tracking (TesterStatistics DD is unreliable in this Wine build)
double g_peakBalance = 0;
double g_maxBalanceDD = 0;

//--- Backtest engine (only active when MQLInfoInteger(MQL_TESTER))
CSwingStructure g_btSwing;
CSwingStructure g_btHTFSwing;  // Daily bias
CSwingStructure g_btH4Swing;   // H4 confirmation bias
CLiquiditySweep g_btSweep;
CFVG            g_btFVG;
CMSS            g_btMSS;
CBreakerBlock   g_btBB;
CCandleFilter   g_btCandle;
int             g_atrHandle = INVALID_HANDLE;
datetime        g_lastBar = 0;
ulong           g_btSigCounter = 0;
datetime        g_lastBullOBTime = 0;
datetime        g_lastBearOBTime = 0;

//+------------------------------------------------------------------+
ENUM_TIMEFRAMES EntryTF()
{
   if(InpTradingMode == "INTRADAY") return PERIOD_M15;
   return PERIOD_H1;
}

//+------------------------------------------------------------------+
int OnInit()
{
   g_prefix = InpSignalPrefix + _Symbol + "_";

   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints(10);
   g_trade.SetTypeFilling(ORDER_FILLING_IOC);

   if(MQLInfoInteger(MQL_TESTER))
   {
      ENUM_TIMEFRAMES etf = EntryTF();
      g_btSwing.Init(_Symbol, etf);
      g_btHTFSwing.Init(_Symbol, PERIOD_W1);
      g_btH4Swing.Init(_Symbol, PERIOD_D1);
      g_btSweep.Init(_Symbol, etf);
      g_btFVG.Init(_Symbol, etf, false);   // no drawing in backtest
      g_btMSS.Init(_Symbol, etf);
      g_btBB.Init(_Symbol, etf, false);
      g_btCandle.Init(_Symbol, etf);
      g_atrHandle = iATR(_Symbol, etf, 14);
      g_lastBar = 0;
   }
   else
   {
      if(GlobalVariableCheck(g_prefix + "Signal_ID"))
         g_lastSignalID = (ulong)GlobalVariableGet(g_prefix + "Signal_ID");
   }

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason) {}

//+------------------------------------------------------------------+
// Write JSON stats file to MQL5\Files\ at end of backtest
//+------------------------------------------------------------------+
double OnTester()
{
   double profit          = TesterStatistics(STAT_PROFIT);
   double trades          = TesterStatistics(STAT_TRADES);
   double wins            = TesterStatistics(STAT_PROFIT_TRADES);
   double losses          = TesterStatistics(STAT_LOSS_TRADES);
   double pf              = TesterStatistics(STAT_PROFIT_FACTOR);
   double sharpe          = TesterStatistics(STAT_SHARPE_RATIO);
   double win_rate        = (trades > 0) ? (wins / trades * 100.0) : 0.0;
   double dd_pct          = g_maxBalanceDD;  // custom tracked — TesterStatistics DD is unreliable in Wine

   string sym  = Symbol();
   string per  = EnumToString((ENUM_TIMEFRAMES)Period());
   string fname = "BLUEGATE_" + sym + "_result.json";

   int fh = FileOpen(fname, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh != INVALID_HANDLE)
   {
      FileWriteString(fh, "{\n");
      FileWriteString(fh, "  \"symbol\": \""      + sym                            + "\",\n");
      FileWriteString(fh, "  \"period\": \""       + per                            + "\",\n");
      FileWriteString(fh, "  \"profit\": "         + DoubleToString(profit,    2)   + ",\n");
      FileWriteString(fh, "  \"trades\": "         + DoubleToString(trades,    0)   + ",\n");
      FileWriteString(fh, "  \"wins\": "           + DoubleToString(wins,      0)   + ",\n");
      FileWriteString(fh, "  \"losses\": "         + DoubleToString(losses,    0)   + ",\n");
      FileWriteString(fh, "  \"win_rate\": "       + DoubleToString(win_rate,  2)   + ",\n");
      FileWriteString(fh, "  \"profit_factor\": "  + DoubleToString(pf,        4)   + ",\n");
      FileWriteString(fh, "  \"max_dd_pct\": "     + DoubleToString(dd_pct,    2)   + ",\n");
      FileWriteString(fh, "  \"sharpe\": "         + DoubleToString(sharpe,    4)   + "\n");
      FileWriteString(fh, "}\n");
      FileClose(fh);
      Print("BLUEGATE report written: ", fname);
   }
   else
      Print("BLUEGATE report ERROR: could not open ", fname);

   return win_rate;  // optimization criterion
}

//+------------------------------------------------------------------+
// Backtest engine: run on every new bar, publish signal via GlobalVars
//+------------------------------------------------------------------+
void BT_RunAnalysis()
{
   datetime curBar = iTime(_Symbol, EntryTF(), 1);
   if(curBar == g_lastBar) return;
   g_lastBar = curBar;

   // Update all modules on confirmed bar[1]
   g_btSwing.Update();
   g_btHTFSwing.Update();
   g_btH4Swing.Update();

   // Register OBs for Strategy B (once per new pivot point)
   {
      datetime newHT = 0, newLT = 0;
      for(int i = 0; i < g_btSwing.Count(); i++)
      {
         SwingPoint sp = g_btSwing.GetSwing(i);
         if(sp.isHigh  && newHT == 0) newHT = sp.time;
         if(!sp.isHigh && newLT == 0) newLT = sp.time;
         if(newHT > 0 && newLT > 0) break;
      }
      if(newHT > 0 && newHT != g_lastBullOBTime)
         { g_lastBullOBTime = newHT; g_btBB.RegisterBullishOB(2); }
      if(newLT > 0 && newLT != g_lastBearOBTime)
         { g_lastBearOBTime = newLT; g_btBB.RegisterBearishOB(2); }
   }
   g_btSweep.Update();
   g_btFVG.Update();

   double lsh = g_btSwing.LastSwingHigh();
   double lsl = g_btSwing.LastSwingLow();
   g_btMSS.Update(lsh, lsl);
   g_btBB.Update();

   // Register swing pivots as additional liquidity targets
   {
      double swSH = g_btSwing.LastSwingHigh();
      double swSL = g_btSwing.LastSwingLow();
      if(swSH > 0) g_btSweep.RegisterLevel(swSH, iTime(_Symbol, EntryTF(), 2), true);
      if(swSL > 0) g_btSweep.RegisterLevel(swSL, iTime(_Symbol, EntryTF(), 2), false);
   }

   bool   mnBull  = (iClose(_Symbol, PERIOD_MN1, 1) > iClose(_Symbol, PERIOD_MN1, 2));
   bool   w1Bull  = (iClose(_Symbol, PERIOD_W1, 1) > iClose(_Symbol, PERIOD_W1, 2));
   bool   d1Bull  = (iClose(_Symbol, PERIOD_D1, 1) > iClose(_Symbol, PERIOD_D1, 2));
   bool   mnConf  = (w1Bull == mnBull) || (d1Bull == mnBull);
   double htfBias = mnConf ? (mnBull ? 1.0 : -1.0) : 0.0;
   double h4Bias  = (w1Bull == d1Bull) ? (w1Bull ? 1.0 : -1.0) : 0.0;

   // --- Strategy A: SMC (LiquiditySweep + FVG + MSS) ---

   // Bullish: sell-side swept, MSS confirmed, active bull FVG
   {
      double sweptLevel = 0;
      if(g_btSweep.SellSideSweep(sweptLevel))
      {
         double sweepLow = g_btSweep.LastSweepWick();
         double _atrArm[1]; double armAtr = 0;
         if(g_atrHandle != INVALID_HANDLE && CopyBuffer(g_atrHandle,0,1,1,_atrArm)==1) armAtr = _atrArm[0];
         if(armAtr == 0 || (sweptLevel - sweepLow) >= armAtr * 0.3)
            g_btMSS.ArmBullishMSS(sweepLow, curBar, lsh);
      }

      if(g_btMSS.IsBullMSSConfirmed() && htfBias > 0 &&
         !HasOpenPosition(g_pos, _Symbol, InpMagicNumber) &&
         !HasPendingOrder(g_order, _Symbol, InpMagicNumber))
      {
         datetime fvgWindow = iTime(_Symbol, EntryTF(), 48);
         if(g_btFVG.HasActiveFVG(FVG_BULL, fvgWindow))
         {
            double entry = g_btFVG.NearestEntry(FVG_BULL, fvgWindow);
            if(entry > 0)
            {
               double sweepLow2 = g_btMSS.GetSweepLow();
               double atr = 0; { double _b[1]; if(g_atrHandle != INVALID_HANDLE && CopyBuffer(g_atrHandle,0,1,1,_b)==1) atr=_b[0]; }
               double buf = (atr > 0) ? atr * InpATRMultiplier : 5 * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
               double sl  = sweepLow2 - buf;
               double rr  = MathAbs(entry - sl);
               double tp1 = entry + rr * InpTPMultiplier;
               double tp2 = entry + 2 * rr;
               double tp3 = entry + 3 * rr;

               int sigStrength = 2 + (h4Bias > 0 ? 1 : 0); // 2=W1 bias, 3=W1+D1 align
               g_btMSS.ResetBullish();
               if(sigStrength >= InpMinStrength)
               {
                  g_btSigCounter++;
                  GlobalVariableSet(g_prefix + "Signal_ID",   (double)g_btSigCounter);
                  GlobalVariableSet(g_prefix + "Signal_Time", (double)TimeCurrent());
                  GlobalVariableSet(g_prefix + "Signal_Type",  1.0);
                  GlobalVariableSet(g_prefix + "Entry",        entry);
                  GlobalVariableSet(g_prefix + "SL",           sl);
                  GlobalVariableSet(g_prefix + "TP1",          tp1);
                  GlobalVariableSet(g_prefix + "TP2",          tp2);
                  GlobalVariableSet(g_prefix + "TP3",          tp3);
                  GlobalVariableSet(g_prefix + "Strength",     (double)sigStrength);
                  GlobalVariableSet(g_prefix + "Strategy",     1.0);
               }
            }
         }
      }
   }

   // Bearish: buy-side swept, MSS confirmed, active bear FVG
   {
      double sweptLevel = 0;
      if(g_btSweep.BuySideSweep(sweptLevel))
      {
         double sweepHigh = g_btSweep.LastSweepWick();
         double _atrArm2[1]; double armAtr2 = 0;
         if(g_atrHandle != INVALID_HANDLE && CopyBuffer(g_atrHandle,0,1,1,_atrArm2)==1) armAtr2 = _atrArm2[0];
         if(armAtr2 == 0 || (sweepHigh - sweptLevel) >= armAtr2 * 0.3)
            g_btMSS.ArmBearishMSS(sweepHigh, curBar, lsl);
      }

      if(g_btMSS.IsBearMSSConfirmed() && htfBias < 0 &&
         !HasOpenPosition(g_pos, _Symbol, InpMagicNumber) &&
         !HasPendingOrder(g_order, _Symbol, InpMagicNumber))
      {
         datetime fvgWindow = iTime(_Symbol, EntryTF(), 48);
         if(g_btFVG.HasActiveFVG(FVG_BEAR, fvgWindow))
         {
            double entry = g_btFVG.NearestEntry(FVG_BEAR, fvgWindow);
            if(entry > 0)
            {
               double sweepHigh2 = g_btMSS.GetSweepHigh();
               double atr = 0; { double _b[1]; if(g_atrHandle != INVALID_HANDLE && CopyBuffer(g_atrHandle,0,1,1,_b)==1) atr=_b[0]; }
               double buf = (atr > 0) ? atr * InpATRMultiplier : 5 * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
               double sl  = sweepHigh2 + buf;
               double rr  = MathAbs(sl - entry);
               double tp1 = entry - rr * InpTPMultiplier;
               double tp2 = entry - 2 * rr;
               double tp3 = entry - 3 * rr;

               int sigStrength = 2 + (h4Bias < 0 ? 1 : 0); // 2=W1 bias, 3=W1+D1 align
               g_btMSS.ResetBearish();
               if(sigStrength >= InpMinStrength)
               {
                  g_btSigCounter++;
                  GlobalVariableSet(g_prefix + "Signal_ID",   (double)g_btSigCounter);
                  GlobalVariableSet(g_prefix + "Signal_Time", (double)TimeCurrent());
                  GlobalVariableSet(g_prefix + "Signal_Type", -1.0);
                  GlobalVariableSet(g_prefix + "Entry",        entry);
                  GlobalVariableSet(g_prefix + "SL",           sl);
                  GlobalVariableSet(g_prefix + "TP1",          tp1);
                  GlobalVariableSet(g_prefix + "TP2",          tp2);
                  GlobalVariableSet(g_prefix + "TP3",          tp3);
                  GlobalVariableSet(g_prefix + "Strength",     (double)sigStrength);
                  GlobalVariableSet(g_prefix + "Strategy",     1.0);
               }
            }
         }
      }
   }

   // --- Strategy B: Breaker Block ---
   {
      double bbEntry = 0, bbSL = 0;

      if(g_btBB.BullishBreakerTriggered(bbEntry, bbSL) && htfBias > 0 &&
         !HasOpenPosition(g_pos, _Symbol, InpMagicNumber) &&
         !HasPendingOrder(g_order, _Symbol, InpMagicNumber))
      {
         double rr  = MathAbs(bbEntry - bbSL);
         double tp1 = bbEntry + rr * InpTPMultiplier;
         double tp2 = bbEntry + 2 * rr;
         double tp3 = bbEntry + 3 * rr;

         int sigStrength = 2 + (h4Bias > 0 ? 1 : 0);
         if(sigStrength >= InpMinStrength)
         {
            g_btSigCounter++;
            GlobalVariableSet(g_prefix + "Signal_ID",   (double)g_btSigCounter);
            GlobalVariableSet(g_prefix + "Signal_Time", (double)TimeCurrent());
            GlobalVariableSet(g_prefix + "Signal_Type",  1.0);
            GlobalVariableSet(g_prefix + "Entry",        bbEntry);
            GlobalVariableSet(g_prefix + "SL",           bbSL);
            GlobalVariableSet(g_prefix + "TP1",          tp1);
            GlobalVariableSet(g_prefix + "TP2",          tp2);
            GlobalVariableSet(g_prefix + "TP3",          tp3);
            GlobalVariableSet(g_prefix + "Strength",     (double)sigStrength);
            GlobalVariableSet(g_prefix + "Strategy",     2.0);
         }
      }

      if(g_btBB.BearishBreakerTriggered(bbEntry, bbSL) && htfBias < 0 &&
         !HasOpenPosition(g_pos, _Symbol, InpMagicNumber) &&
         !HasPendingOrder(g_order, _Symbol, InpMagicNumber))
      {
         double rr  = MathAbs(bbSL - bbEntry);
         double tp1 = bbEntry - rr * InpTPMultiplier;
         double tp2 = bbEntry - 2 * rr;
         double tp3 = bbEntry - 3 * rr;

         int sigStrength = 2 + (h4Bias < 0 ? 1 : 0);
         if(sigStrength >= InpMinStrength)
         {
            g_btSigCounter++;
            GlobalVariableSet(g_prefix + "Signal_ID",   (double)g_btSigCounter);
            GlobalVariableSet(g_prefix + "Signal_Time", (double)TimeCurrent());
            GlobalVariableSet(g_prefix + "Signal_Type", -1.0);
            GlobalVariableSet(g_prefix + "Entry",        bbEntry);
            GlobalVariableSet(g_prefix + "SL",           bbSL);
            GlobalVariableSet(g_prefix + "TP1",          tp1);
            GlobalVariableSet(g_prefix + "TP2",          tp2);
            GlobalVariableSet(g_prefix + "TP3",          tp3);
            GlobalVariableSet(g_prefix + "Strength",     (double)sigStrength);
            GlobalVariableSet(g_prefix + "Strategy",     2.0);
         }
      }
   }
}

//+------------------------------------------------------------------+
void TryPlaceOrder()
{
   if(!GlobalVariableCheck(g_prefix + "Signal_ID")) return;

   ulong sigID = (ulong)GlobalVariableGet(g_prefix + "Signal_ID");
   double sigTime = GlobalVariableCheck(g_prefix + "Signal_Time") ?
                    GlobalVariableGet(g_prefix + "Signal_Time") : (double)sigID;
   if(TimeCurrent() - (datetime)sigTime > ExpirySeconds()) return;
   if(sigID == g_lastSignalID) return;

   int strength = (int)GlobalVariableGet(g_prefix + "Strength");
   if(strength < InpMinStrength) return;

   int spread = (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   if(spread > InpMaxSpreadPoints) return;

   if(!InpSyntheticMode && InpTradingMode != "SWING" && !InSession()) return;

   if(HasOpenPosition(g_pos, _Symbol, InpMagicNumber) || HasPendingOrder(g_order, _Symbol, InpMagicNumber)) return;

   double entry = GlobalVariableGet(g_prefix + "Entry");
   double sl    = GlobalVariableGet(g_prefix + "SL");
   double tp1   = GlobalVariableGet(g_prefix + "TP1");
   double tp2   = GlobalVariableGet(g_prefix + "TP2");
   double tp3   = GlobalVariableGet(g_prefix + "TP3");
   bool   isBuy = (GlobalVariableGet(g_prefix + "Signal_Type") > 0);

   double lots = CalcLots(entry, sl);
   if(lots <= 0) return;

   int stratCode = (int)GlobalVariableGet(g_prefix + "Strategy");
   string stratName = (stratCode == 1) ? "SMC" : ((stratCode == 2) ? "BREAKER" : "BREAKER (Reversal)");
   string comment = "BG_" + stratName;

   datetime expiration = TimeCurrent() + ExpirySeconds();
   double openPrice = entry;
   bool success = false;

   double stopsLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * SymbolInfoDouble(_Symbol, SYMBOL_POINT);

   if(isBuy)
   {
      double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      if(ask <= entry + stopsLevel)
         openPrice = ask - stopsLevel - SymbolInfoDouble(_Symbol, SYMBOL_POINT);
      else
         openPrice = entry;

      success = g_trade.BuyLimit(lots, openPrice, _Symbol, sl, tp1, ORDER_TIME_SPECIFIED, expiration, comment);
   }
   else
   {
      double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(bid >= entry - stopsLevel)
         openPrice = bid + stopsLevel + SymbolInfoDouble(_Symbol, SYMBOL_POINT);
      else
         openPrice = entry;

      success = g_trade.SellLimit(lots, openPrice, _Symbol, sl, tp1, ORDER_TIME_SPECIFIED, expiration, comment);
   }

   double pipSize2 = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   int    dig2     = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   if(dig2 == 3 || dig2 == 5) pipSize2 *= 10;
   double slPipsLog = MathAbs(entry - sl) / pipSize2;

   Print("BLUEGATE signal: ", isBuy ? "BUY" : "SELL", " entry=", entry,
         " sl=", sl, " sl_pips=", DoubleToString(slPipsLog, 1),
         " lots=", lots, " [", stratName, "]");

   if(success)
   {
      g_pendingTicket = g_trade.ResultOrder();
      g_lastSignalID  = sigID;
   }
}

//+------------------------------------------------------------------+
void OnTick()
{
   double curBal = AccountInfoDouble(ACCOUNT_BALANCE);
   if(g_peakBalance == 0) g_peakBalance = curBal;
   if(curBal > g_peakBalance) g_peakBalance = curBal;
   if(g_peakBalance > 0)
   {
      double curDD = (g_peakBalance - curBal) / g_peakBalance * 100.0;
      if(curDD > g_maxBalanceDD) g_maxBalanceDD = curDD;
   }

   if(MQLInfoInteger(MQL_TESTER))
      BT_RunAnalysis();

   TryPlaceOrder();
   ManageOpenPositions();
}

//+------------------------------------------------------------------+
void ManageOpenPositions()
{
   if(!g_pos.SelectByMagic(_Symbol, InpMagicNumber)) return;

   ulong curTicket = g_pos.Ticket();

   HistorySelectByPosition(curTicket);
   double initVol = 0;
   int partialsTaken = 0;

   int totalDeals = HistoryDealsTotal();
   for(int i = 0; i < totalDeals; i++)
   {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(HistoryDealGetInteger(dealTicket, DEAL_ENTRY) == DEAL_ENTRY_IN)
         initVol += HistoryDealGetDouble(dealTicket, DEAL_VOLUME);
      else if(HistoryDealGetInteger(dealTicket, DEAL_ENTRY) == DEAL_ENTRY_OUT)
         partialsTaken++;
   }

   double openVol  = g_pos.Volume();
   if(initVol == 0) initVol = openVol;

   bool s_tp1Hit = (partialsTaken >= 1);
   bool s_tp2Hit = (partialsTaken >= 2);

   double tp1   = GlobalVariableGet(g_prefix + "TP1");
   double tp2   = GlobalVariableGet(g_prefix + "TP2");
   double tp3   = GlobalVariableGet(g_prefix + "TP3");
   double entry = GlobalVariableGet(g_prefix + "Entry");
   bool   isBuy = (g_pos.PositionType() == POSITION_TYPE_BUY);
   double curPrice = isBuy ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double lotStep  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   bool tp1Reached = isBuy ? (curPrice >= tp1) : (curPrice <= tp1);
   bool tp2Reached = isBuy ? (curPrice >= tp2) : (curPrice <= tp2);

   if(!s_tp1Hit && tp1Reached)
   {
      double closeVol = MathMax(MathFloor(initVol * 0.33 / lotStep) * lotStep, minLot);
      if(closeVol < openVol)
         g_trade.PositionClosePartial(curTicket, closeVol);
      g_trade.PositionModify(curTicket, entry, tp3); // SL→BE always, TP→TP3
   }
   else if(s_tp1Hit && !s_tp2Hit && tp2Reached)
   {
      double closeVol = MathMax(MathFloor(initVol * 0.33 / lotStep) * lotStep, minLot);
      if(closeVol < openVol)
         g_trade.PositionClosePartial(curTicket, closeVol);
      g_trade.PositionModify(curTicket, tp1, tp3); // trail SL to TP1, locking profit
   }
}

//+------------------------------------------------------------------+
double CalcLots(double entry, double sl)
{
   double balance    = AccountInfoDouble(ACCOUNT_BALANCE);
   double riskAmount = balance * InpRiskPercent / 100.0;
   double pipSize    = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   int    digits     = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   if(digits == 3 || digits == 5) pipSize *= 10;

   double slPips     = MathAbs(entry - sl) / pipSize;
   if(slPips < 5.0) return 0;  // reject if SL < 5 pips — prevents massive lots from tiny RR

   double tickVal    = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize   = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickVal <= 0 || tickSize <= 0) return 0;

   double pipValue   = (tickVal / tickSize) * pipSize;
   double lots       = riskAmount / (slPips * pipValue);

   double minLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   lots = MathFloor(lots / lotStep) * lotStep;
   return MathMin(MathMax(lots, minLot), maxLot);
}

//+------------------------------------------------------------------+
bool InSession()
{
   MqlDateTime dt;
   TimeToStruct(TimeGMT(), dt);
   int h = dt.hour;
   bool london = (h >= InpLondonStartHour && h < InpLondonEndHour);
   bool ny     = (h >= InpNYStartHour     && h < InpNYEndHour);
   return (london || ny);
}

//+------------------------------------------------------------------+
int ExpirySeconds()
{
   string mode = InpTradingMode;
   if(mode == "SWING")     return InpSwingExpiryHours    * 3600;
   if(mode == "INTRADAY")  return InpIntradayExpiryHours * 3600;
   return InpSwingExpiryHours * 3600;
}
