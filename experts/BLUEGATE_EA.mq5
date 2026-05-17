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

//+------------------------------------------------------------------+
int OnInit()
{
   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints(10);
   g_trade.SetTypeFilling(ORDER_FILLING_IOC);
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

      double entry = GlobalVariableGet("BG_Entry");
      double sl    = GlobalVariableGet("BG_SL");
      double tp1   = GlobalVariableGet("BG_TP1");
      double tp2   = GlobalVariableGet("BG_TP2");
      double tp3   = GlobalVariableGet("BG_TP3");
      bool   isBuy = (GlobalVariableGet("BG_Signal_Type") > 0);

      double lots  = CalcLots(entry, sl);
      if(lots <= 0) goto ManageExisting;

      ENUM_ORDER_TYPE otype = isBuy ? ORDER_TYPE_BUY_LIMIT : ORDER_TYPE_SELL_LIMIT;
      datetime expiry = TimeCurrent() + ExpirySeconds();

      if(g_trade.OrderOpen(_Symbol, otype, lots, 0, entry, sl, tp1, ORDER_TIME_SPECIFIED, expiry, "BLUEGATE"))
      {
         g_pendingTicket = g_trade.ResultOrder();
         g_lastSignalID  = sigID;
         Print("BLUEGATE order placed: ", isBuy ? "BUY LIMIT" : "SELL LIMIT",
               " @ ", entry, " SL:", sl, " TP1:", tp1, " Lots:", lots);
      }
   }

ManageExisting:
   ManageOpenPositions();
}

//+------------------------------------------------------------------+
void ManageOpenPositions()
{
   if(!g_pos.SelectByMagic(_Symbol, InpMagicNumber)) return;

   static ulong  s_ticket  = 0;
   static double s_initVol = 0;
   static bool   s_tp1Hit  = false;
   static bool   s_tp2Hit  = false;

   ulong curTicket = g_pos.Ticket();
   if(curTicket != s_ticket)
   {
      s_ticket  = curTicket;
      s_initVol = g_pos.Volume();
      s_tp1Hit  = false;
      s_tp2Hit  = false;
   }

   double tp1   = GlobalVariableGet("BG_TP1");
   double tp2   = GlobalVariableGet("BG_TP2");
   double tp3   = GlobalVariableGet("BG_TP3");
   double entry = GlobalVariableGet("BG_Entry");
   bool   isBuy = (g_pos.PositionType() == POSITION_TYPE_BUY);
   double curPrice = isBuy ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double openVol  = g_pos.Volume();
   double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double lotStep  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   bool tp1Reached = isBuy ? (curPrice >= tp1) : (curPrice <= tp1);
   bool tp2Reached = isBuy ? (curPrice >= tp2) : (curPrice <= tp2);

   if(!s_tp1Hit && tp1Reached)
   {
      double closeVol = MathMax(MathFloor(s_initVol * 0.33 / lotStep) * lotStep, minLot);
      if(closeVol < openVol && g_trade.PositionClosePartial(curTicket, closeVol))
      {
         g_trade.PositionModify(curTicket, entry, tp3); // SL→breakeven, TP→TP3
         s_tp1Hit = true;
      }
   }
   else if(s_tp1Hit && !s_tp2Hit && tp2Reached)
   {
      double closeVol = MathMax(MathFloor(s_initVol * 0.33 / lotStep) * lotStep, minLot);
      if(closeVol < openVol && g_trade.PositionClosePartial(curTicket, closeVol))
         s_tp2Hit = true;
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
