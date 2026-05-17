//+------------------------------------------------------------------+
//| BLUEGATE_EA.mq5                                                 |
//| Execution only — reads GlobalVars from BLUEGATE_Indicator       |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.00"

#include <Trade\Trade.mqh>
#include <Trade\PositionInfo.mqh>
#include <Trade\OrderInfo.mqh>

//--- Inputs
input double InpRiskPercent      = 1.0;    // Risk % per trade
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

//--- Objects
CTrade        g_trade;
CPositionInfo g_pos;
COrderInfo    g_order;

//--- State
ulong  g_lastSignalID = 0;
ulong  g_pendingTicket = 0;

//--- Cache
ulong  g_cachedSignalID = 0;
double g_cachedEntry = 0;
double g_cachedSL = 0;
double g_cachedTP1 = 0;
double g_cachedTP2 = 0;
double g_cachedTP3 = 0;
bool   g_cachedIsBuy = false;

//+------------------------------------------------------------------+
int OnInit()
{
   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints(10);
   g_trade.SetTypeFilling(ORDER_FILLING_IOC);
   
   // Prevent Ghost Trades by syncing to latest known signal on boot
   if(GlobalVariableCheck("BG_Signal_ID"))
      g_lastSignalID = (ulong)GlobalVariableGet("BG_Signal_ID");
      
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason) {}

//+------------------------------------------------------------------+
void OnTick()
{
   // --- Read GlobalVariables ---
   if(!GlobalVariableCheck("BG_Signal_ID")) return;

   ulong sigID    = (ulong)GlobalVariableGet("BG_Signal_ID");

   if(sigID != g_cachedSignalID)
   {
      g_cachedSignalID = sigID;
      g_cachedEntry    = GlobalVariableGet("BG_Entry");
      g_cachedSL       = GlobalVariableGet("BG_SL");
      g_cachedTP1      = GlobalVariableGet("BG_TP1");
      g_cachedTP2      = GlobalVariableGet("BG_TP2");
      g_cachedTP3      = GlobalVariableGet("BG_TP3");
      g_cachedIsBuy    = (GlobalVariableGet("BG_Signal_Type") > 0);
   }

   if(TimeCurrent() - (datetime)sigID > ExpirySeconds()) goto ManageExisting;
   if(sigID == g_lastSignalID) goto ManageExisting;

   {
      int    strength = (int)GlobalVariableGet("BG_Strength");
      if(strength < InpMinStrength) goto ManageExisting;

      // --- Spread filter ---
      int spread = (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
      if(spread > InpMaxSpreadPoints) goto ManageExisting;

      // --- Session filter ---
      if(!InpSyntheticMode && !InSession()) goto ManageExisting;

      // --- One trade max per symbol ---
      if(HasOpenPosition() || HasPendingOrder()) goto ManageExisting;

      double entry = g_cachedEntry;
      double sl    = g_cachedSL;
      double tp1   = g_cachedTP1;
      double tp2   = g_cachedTP2;
      double tp3   = g_cachedTP3;
      bool   isBuy = g_cachedIsBuy;

      double lots  = CalcLots(entry, sl);
      if(lots <= 0) goto ManageExisting;

      int stratCode = (int)GlobalVariableGet("BG_Strategy");
      string stratName = (stratCode == 1) ? "SMC" : ((stratCode == 2) ? "BREAKER" : "BREAKER (Reversal)");
      string comment = "BG_" + stratName;

      g_trade.SetTypeTime(ORDER_TIME_SPECIFIED);
      datetime expiration = TimeCurrent() + ExpirySeconds();
      double openPrice = entry;
      bool success = false;
      
      if(isBuy)
      {
         double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
         openPrice = (ask < entry) ? ask : entry;
         success = g_trade.BuyLimit(lots, openPrice, _Symbol, sl, tp3, ORDER_TIME_SPECIFIED, expiration, comment);
      }
      else
      {
         double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
         openPrice = (bid > entry) ? bid : entry;
         success = g_trade.SellLimit(lots, openPrice, _Symbol, sl, tp3, ORDER_TIME_SPECIFIED, expiration, comment);
      }

      if(success)
      {
         g_pendingTicket = g_trade.ResultOrder();
         g_lastSignalID = sigID;
         Print("BLUEGATE order placed: ", isBuy ? "BUY LIMIT" : "SELL LIMIT",
               " [", stratName, "] @ ", openPrice, " SL:", sl, " TP3:", tp3, " Lots:", lots, " Expiry: ", TimeToString(expiration));
      }
   }

ManageExisting:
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
   
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(HistoryDealGetInteger(dealTicket, DEAL_ENTRY) == DEAL_ENTRY_IN)
         initVol += HistoryDealGetDouble(dealTicket, DEAL_VOLUME);
      else if(HistoryDealGetInteger(dealTicket, DEAL_ENTRY) == DEAL_ENTRY_OUT)
         partialsTaken++;
   }
   
   double openVol  = g_pos.Volume();
   if(initVol == 0) initVol = openVol; // fallback just in case
   
   bool s_tp1Hit = (partialsTaken >= 1);
   bool s_tp2Hit = (partialsTaken >= 2);

   double tp1   = g_cachedTP1;
   double tp2   = g_cachedTP2;
   double tp3   = g_cachedTP3;
   double entry = g_cachedEntry;
   bool   isBuy = (g_pos.PositionType() == POSITION_TYPE_BUY);
   double curPrice = isBuy ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double lotStep  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   bool tp1Reached = isBuy ? (curPrice >= tp1) : (curPrice <= tp1);
   bool tp2Reached = isBuy ? (curPrice >= tp2) : (curPrice <= tp2);

   if(!s_tp1Hit && tp1Reached)
   {
      double closeVol = MathMax(MathFloor(initVol * 0.33 / lotStep) * lotStep, minLot);
      if(closeVol < openVol && g_trade.PositionClosePartial(curTicket, closeVol))
      {
         g_trade.PositionModify(curTicket, entry, tp3); // SL→breakeven, TP→TP3
      }
   }
   else if(s_tp1Hit && !s_tp2Hit && tp2Reached)
   {
      double closeVol = MathMax(MathFloor(initVol * 0.33 / lotStep) * lotStep, minLot);
      if(closeVol < openVol)
         g_trade.PositionClosePartial(curTicket, closeVol);
      // remainder trails to TP3 (TP already set to tp3 at TP1 hit)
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
   if(slPips <= 0) return 0;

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
   return InpSwingExpiryHours * 3600; // synthetic: use swing expiry
}

//+------------------------------------------------------------------+
bool HasOpenPosition()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(g_pos.SelectByIndex(i))
         if(g_pos.Symbol() == _Symbol && g_pos.Magic() == InpMagicNumber)
            return true;
   }
   return false;
}

//+------------------------------------------------------------------+
bool HasPendingOrder()
{
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      if(g_order.SelectByIndex(i))
         if(g_order.Symbol() == _Symbol && g_order.Magic() == InpMagicNumber)
            return true;
   }
   return false;
}
