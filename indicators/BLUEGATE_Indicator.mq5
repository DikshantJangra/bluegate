//+------------------------------------------------------------------+
//| BLUEGATE_Indicator.mq5                                          |
//| SMC Indicator — Analysis only. Writes signals to GlobalVars.    |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.00"
#property indicator_chart_window
#property indicator_plots 0


#include "../core/SwingStructure.mqh"
#include "../core/LiquiditySweep.mqh"
#include "../core/FVG.mqh"
#include "../core/MSS.mqh"
#include "../core/BreakerBlock.mqh"
#include "../core/CandleFilter.mqh"

//--- Inputs
input string           InpStrategyFilter  = "ALL";      // Strategy Filter: ALL | SMC | BREAKER
input string           InpTradingMode     = "SWING";    // Trading Mode: SWING | INTRADAY | SYNTHETIC
input int              InpMinStrength     = 2;          // Signal Strength Filter (1=Low,2=Med,3=High)
input bool             InpAlertsEnabled   = true;       // Push Alerts On/Off
input int              InpATRPeriod       = 14;         // ATR Period (Volume Filter)
input double           InpATRMultiplier   = 1.0;        // Min ATR multiplier for valid candle
input ENUM_TIMEFRAMES  InpHTF             = PERIOD_MN1; // HTF Bias Timeframe
input string           InpSignalPrefix    = "BG_";      // Signal GlobalVariable Prefix

//--- Internal state
CSwingStructure  g_swing;
CLiquiditySweep  g_liq;
CFVG             g_fvg;
CMSS             g_mss;
CBreakerBlock    g_bb;
CCandleFilter    g_candle;

int    g_atrHandle;
ulong  g_lastSignalID = 0;
datetime g_lastBarTime = 0;
string g_prefix;

struct PendingSetup {
   bool active;
   bool isBuy;
   double entry;
   double sl;
   string strategy;
   int strength;
};

PendingSetup g_setup;

//--- Background bias objects
string OBJ_BG = "BG_HTF_Bias";

//+------------------------------------------------------------------+
int OnInit()
{
   g_prefix = InpSignalPrefix + _Symbol + "_";

   g_swing.Init(_Symbol, Period());
   g_liq.Init(_Symbol, Period(), 10);
   g_fvg.Init(_Symbol, Period(), true);
   g_mss.Init(_Symbol, Period());
   g_bb.Init(_Symbol, Period(), true);
   g_candle.Init(_Symbol, Period());

   g_atrHandle = iATR(_Symbol, Period(), InpATRPeriod);
   if(g_atrHandle == INVALID_HANDLE) { Print("ATR init failed"); return INIT_FAILED; }

   // Seed swing/liq from history
   g_liq.ScanLevels(200);

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(g_atrHandle);
   ObjectDelete(0, OBJ_BG);
   ObjectDelete(0, "BG_LogoPanel");
   ObjectDelete(0, "BG_LogoWatermark");
   ObjectsDeleteAll(0, "BG_FVG_");
   ObjectsDeleteAll(0, "BG_BB_");
   ObjectsDeleteAll(0, "BG_SL_");
   ObjectsDeleteAll(0, "BG_TP_");
   ObjectsDeleteAll(0, "BG_HIST_");
   ObjectsDeleteAll(0, "BG_ARW_");
}

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   // First load — draw historical signals
   if(prev_calculated == 0) ScanHistory(300);

   // Only process on new bar
   if(time[rates_total - 1] == g_lastBarTime) return rates_total;
   g_lastBarTime = time[rates_total - 1];

   // --- ATR volume filter ---
   double atr[1];
   if(CopyBuffer(g_atrHandle, 0, 1, 1, atr) < 1) return rates_total;
   double candleRange = iHigh(_Symbol, Period(), 1) - iLow(_Symbol, Period(), 1);
   bool passesATR = (candleRange >= atr[0] * InpATRMultiplier);

   // --- HTF Bias ---
   bool htfBullish = HTFBias();
   DrawBiasBackground(htfBullish);

   // --- Update modules ---
   g_swing.Update();
   g_liq.Update();
   g_fvg.Update();
   g_mss.Update(g_swing.LastSwingHigh(), g_swing.LastSwingLow());
   RegisterOrderBlocks(atr[0]);
   g_bb.Update();

   // --- SMC Model: Sweep → FVG → MSS ---
   double sweptLevel = 0;
   bool   signal     = false;
   bool   isBuy      = false;
   double entry = 0, sl = 0, tp1 = 0, tp2 = 0, tp3 = 0;
   int    strength   = 0;
   string strategy   = "";

   bool bullCandle = g_candle.IsBullishConfirmation(1);
   bool bearCandle = g_candle.IsBearishConfirmation(1);

   // --- Retest & Candle Confirmation for Pending Setups (Virtual Limit Orders) ---
   if(g_setup.active)
   {
       double pLow  = iLow(_Symbol, Period(), 1);
       double pHigh = iHigh(_Symbol, Period(), 1);
       
       if(g_setup.isBuy)
       {
           if(pLow <= g_setup.entry && pLow > g_setup.sl)
           {
               if(bullCandle)
               {
                   CANDLE_PATTERN cpat = g_candle.Detect(1);
                   bool strongPat = (cpat == CP_MORNING_STAR || cpat == CP_OB_RECLAIM_BULL);
                   isBuy    = true;
                   signal   = true;
                   entry    = g_setup.entry;
                   sl       = g_setup.sl;
                   strategy = g_setup.strategy;
                   strength = (strongPat && g_setup.strength == 2) ? 3 : g_setup.strength;
                   g_setup.active = false;
               }
           }
           else if(pLow <= g_setup.sl) g_setup.active = false; // invalidated
       }
       else
       {
           if(pHigh >= g_setup.entry && pHigh < g_setup.sl)
           {
               if(bearCandle)
               {
                   CANDLE_PATTERN cpat = g_candle.Detect(1);
                   bool strongPat = (cpat == CP_EVENING_STAR || cpat == CP_OB_REJECTION_BEAR);
                   isBuy    = false;
                   signal   = true;
                   entry    = g_setup.entry;
                   sl       = g_setup.sl;
                   strategy = g_setup.strategy;
                   strength = (strongPat && g_setup.strength == 2) ? 3 : g_setup.strength;
                   g_setup.active = false;
               }
           }
           else if(pHigh >= g_setup.sl) g_setup.active = false; // invalidated
       }
   }

   if(!signal && passesATR && htfBullish && (InpStrategyFilter == "ALL" || InpStrategyFilter == "SMC"))
   {
      if(g_liq.SellSideSweep(sweptLevel))
      {
         g_mss.ArmBullishMSS(iLow(_Symbol, Period(), 1), iTime(_Symbol, Period(), 1), g_swing.LastSwingHigh());
      }
      if(g_mss.IsBullMSSConfirmed() && g_fvg.HasActiveFVG(FVG_BULL, g_mss.GetBullSweepTime()))
      {
         double fvgMid = g_fvg.NearestEntry(FVG_BULL, g_mss.GetBullSweepTime());
         double obProx = GetOBProximalEdge(true, 1);
         g_setup.active = true;
         g_setup.isBuy  = true;
         g_setup.entry  = (obProx > fvgMid && obProx != 0) ? obProx : fvgMid;
         g_setup.sl     = g_mss.GetSweepLow() - 5 * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
         g_setup.strategy = "SMC";
         g_setup.strength = CalcStrength(true, true);
         g_mss.ResetBullish(); // Setup queued
      }
   }

   if(!signal && passesATR && !htfBullish && (InpStrategyFilter == "ALL" || InpStrategyFilter == "SMC"))
   {
      if(g_liq.BuySideSweep(sweptLevel))
      {
         g_mss.ArmBearishMSS(iHigh(_Symbol, Period(), 1), iTime(_Symbol, Period(), 1), g_swing.LastSwingLow());
      }
      if(g_mss.IsBearMSSConfirmed() && g_fvg.HasActiveFVG(FVG_BEAR, g_mss.GetBearSweepTime()))
      {
         double fvgMid = g_fvg.NearestEntry(FVG_BEAR, g_mss.GetBearSweepTime());
         double obProx = GetOBProximalEdge(false, 1);
         g_setup.active = true;
         g_setup.isBuy  = false;
         g_setup.entry  = (obProx < fvgMid && obProx != 0) ? obProx : fvgMid;
         g_setup.sl     = g_mss.GetSweepHigh() + 5 * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
         g_setup.strategy = "SMC";
         g_setup.strength = CalcStrength(false, true);
         g_mss.ResetBearish(); // Setup queued
      }
   }

   // --- Breaker Block Model ---
   if(!signal && !g_setup.active && passesATR && (InpStrategyFilter == "ALL" || InpStrategyFilter == "BREAKER"))
   {
      double bbEntry = 0, bbSL = 0;
      if(g_bb.BullishBreakerTriggered(bbEntry, bbSL))
      {
         g_setup.active = true;
         g_setup.isBuy  = true;
         g_setup.entry  = bbEntry;
         g_setup.sl     = bbSL;
         g_setup.strategy = htfBullish ? "BREAKER" : "BREAKER (Reversal)";
         g_setup.strength = CalcStrength(true, false);
      }
      else if(g_bb.BearishBreakerTriggered(bbEntry, bbSL))
      {
         g_setup.active = true;
         g_setup.isBuy  = false;
         g_setup.entry  = bbEntry;
         g_setup.sl     = bbSL;
         g_setup.strategy = !htfBullish ? "BREAKER" : "BREAKER (Reversal)";
         g_setup.strength = CalcStrength(false, false);
      }
   }

   DrawUIPanel(signal, isBuy, entry, sl, strength, strategy);

   if(!signal || strength < InpMinStrength) return rates_total;

   // --- TP levels (1:1, 1:2, 1:3 RR) ---
   double slDist = MathAbs(entry - sl);
   if(isBuy)
   {
      tp1 = entry + slDist * 1.0;
      tp2 = entry + slDist * 2.0;
      tp3 = entry + slDist * 3.0;
   }
   else
   {
      tp1 = entry - slDist * 1.0;
      tp2 = entry - slDist * 2.0;
      tp3 = entry - slDist * 3.0;
   }

   // --- Draw signal arrow ---
   string arwName = "BG_ARW_" + IntegerToString((int)TimeCurrent());
   datetime arwTime = iTime(_Symbol, Period(), 1);
   double   arwPrice = isBuy ? iLow(_Symbol, Period(), 1) - slDist * 0.3
                              : iHigh(_Symbol, Period(), 1) + slDist * 0.3;
   ObjectCreate(0, arwName, OBJ_ARROW, 0, arwTime, arwPrice);
   ObjectSetInteger(0, arwName, OBJPROP_ARROWCODE, isBuy ? 233 : 234);
   ObjectSetInteger(0, arwName, OBJPROP_COLOR,     isBuy ? clrDodgerBlue : clrOrangeRed);
   ObjectSetInteger(0, arwName, OBJPROP_WIDTH,     3);
   ObjectSetInteger(0, arwName, OBJPROP_SELECTABLE, false);

   // --- Draw levels ---
   DrawLevels(entry, sl, tp1, tp2, tp3, isBuy);

   // --- Write GlobalVariables ---
   ulong sigID = (ulong)TimeCurrent();
   double stratVal = 1.0;
   if(strategy == "SMC") stratVal = 1.0;
   else if(strategy == "BREAKER") stratVal = 2.0;
   else if(strategy == "BREAKER (Reversal)") stratVal = 3.0;

   GlobalVariableSet(g_prefix + "Signal_ID",   (double)sigID);
   GlobalVariableSet(g_prefix + "Signal_Type", isBuy ? 1.0 : -1.0);
   GlobalVariableSet(g_prefix + "Entry",       entry);
   GlobalVariableSet(g_prefix + "SL",          sl);
   GlobalVariableSet(g_prefix + "TP1",         tp1);
   GlobalVariableSet(g_prefix + "TP2",         tp2);
   GlobalVariableSet(g_prefix + "TP3",         tp3);
   GlobalVariableSet(g_prefix + "Strength",    (double)strength);
   GlobalVariableSet(g_prefix + "Strategy",    stratVal);
   GlobalVariableSet(g_prefix + "Mode",        InpTradingMode == "SWING" ? 1.0 : (InpTradingMode == "INTRADAY" ? 2.0 : 3.0));

   g_lastSignalID = sigID;

   // --- Alert ---
   if(InpAlertsEnabled)
   {
      string dir      = isBuy ? "BUY LIMIT" : "SELL LIMIT";
      string strLabel = strength == 3 ? "HIGH PROBABILITY" : (strength == 2 ? "STRONG" : (strength == 1 ? "MODERATE" : "WEAK"));
      string strat    = strategy == "SMC" ? "Sweep+FVG" : "Breaker Block";
      string tfStr    = StringFormat("%dM", PeriodSeconds(Period()) / 60);
      string msg = StringFormat("BLUE GATE AI [%s]: %s on %s | Entry: %.5f | SL: %.5f | TP1: %.5f | Strength: %s | Strategy: %s | TF: %s",
                                InpTradingMode, dir, _Symbol, entry, sl, tp1, strLabel, strat, tfStr);
      SendNotification(msg);
      Alert(msg);
   }

   return rates_total;
}

//+------------------------------------------------------------------+
void ScanHistory(int lookback)
{
   double atrBuf[];
   ArraySetAsSeries(atrBuf, true);
   int copied = CopyBuffer(g_atrHandle, 0, 0, lookback, atrBuf);
   if(copied < 10) return;

   for(int i = MathMin(copied - 2, lookback - 1); i >= 2; i--)
   {
      double atr = atrBuf[i];
      if(atr <= 0) continue;

      double o = iOpen(_Symbol,  Period(), i);
      double c = iClose(_Symbol, Period(), i);
      double h = iHigh(_Symbol,  Period(), i);
      double l = iLow(_Symbol,   Period(), i);
      if(MathAbs(c - o) < atr * 0.7) continue;

      bool isBull = (c > o);

      // HTF bias at this historical bar
      double htfC1 = iClose(_Symbol, InpHTF, i + 1);
      double htfC2 = iClose(_Symbol, InpHTF, i + 2);
      bool   bias  = (htfC1 > htfC2);

      // Look for a swept swing in the 3-10 bars before this candle
      bool sweptLow = false, sweptHigh = false;
      for(int j = i + 2; j <= i + 10 && j < copied - 1; j++)
      {
         double jl = iLow(_Symbol,  Period(), j);
         double jh = iHigh(_Symbol, Period(), j);
         double jlP = iLow(_Symbol,  Period(), j + 1);
         double jlN = iLow(_Symbol,  Period(), j - 1);
         double jhP = iHigh(_Symbol, Period(), j + 1);
         double jhN = iHigh(_Symbol, Period(), j - 1);

         if(jl < jlP && jl < jlN && l < jl) { sweptLow  = true; break; }
         if(jh > jhP && jh > jhN && h > jh) { sweptHigh = true; break; }
      }

      string name = "";
      if(isBull && sweptLow && bias)
      {
         name = "BG_HIST_BUY_" + IntegerToString(i);
         if(ObjectFind(0, name) < 0)
         {
            ObjectCreate(0, name, OBJ_ARROW, 0, iTime(_Symbol, Period(), i), l - atr * 0.5);
            ObjectSetInteger(0, name, OBJPROP_ARROWCODE, 233);
            ObjectSetInteger(0, name, OBJPROP_COLOR,     clrDodgerBlue);
            ObjectSetInteger(0, name, OBJPROP_WIDTH,     2);
            ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         }
      }
      else if(!isBull && sweptHigh && !bias)
      {
         name = "BG_HIST_SELL_" + IntegerToString(i);
         if(ObjectFind(0, name) < 0)
         {
            ObjectCreate(0, name, OBJ_ARROW, 0, iTime(_Symbol, Period(), i), h + atr * 0.5);
            ObjectSetInteger(0, name, OBJPROP_ARROWCODE, 234);
            ObjectSetInteger(0, name, OBJPROP_COLOR,     clrOrangeRed);
            ObjectSetInteger(0, name, OBJPROP_WIDTH,     2);
            ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         }
      }
   }
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
double GetOBProximalEdge(bool isBullish, int displaceBar)
{
   if(isBullish)
   {
      for(int j = displaceBar + 1; j <= displaceBar + 5; j++)
         if(iClose(_Symbol, Period(), j) < iOpen(_Symbol, Period(), j))
            return iHigh(_Symbol, Period(), j);
   }
   else
   {
      for(int j = displaceBar + 1; j <= displaceBar + 5; j++)
         if(iClose(_Symbol, Period(), j) > iOpen(_Symbol, Period(), j))
            return iLow(_Symbol, Period(), j);
   }
   return 0;
}

//+------------------------------------------------------------------+
// Detect displacement candles and register preceding OBs with CBreakerBlock
void RegisterOrderBlocks(double atr)
{
   double pt = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   // Scan bars 2-15; bar[1] is the just-closed candle being analyzed
   for(int i = 2; i <= 15; i++)
   {
      double o = iOpen(_Symbol,  Period(), i);
      double c = iClose(_Symbol, Period(), i);
      double range = MathAbs(c - o);
      if(range < atr * InpATRMultiplier) continue;

      bool bullDisplace = (c > o);  // strong bull bar = potential bearish OB setup
      bool bearDisplace = (c < o);  // strong bear bar = potential bullish OB setup

      if(bullDisplace)
      {
         // Find the last bearish candle before this displacement (it's the bullish OB)
         for(int j = i + 1; j <= i + 5; j++)
         {
            if(iClose(_Symbol, Period(), j) < iOpen(_Symbol, Period(), j))
            {
               g_bb.RegisterBearishOB(j);
               break;
            }
         }
      }
      else if(bearDisplace)
      {
         // Find the last bullish candle before this displacement (it's the bearish OB)
         for(int j = i + 1; j <= i + 5; j++)
         {
            if(iClose(_Symbol, Period(), j) > iOpen(_Symbol, Period(), j))
            {
               g_bb.RegisterBullishOB(j);
               break;
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
bool HTFBias()
{
   ENUM_TIMEFRAMES p1 = (InpTradingMode == "SWING") ? PERIOD_W1 : PERIOD_H4;
   ENUM_TIMEFRAMES p2 = (InpTradingMode == "SWING") ? PERIOD_D1 : PERIOD_H1;
   
   double htfClose1 = iClose(_Symbol, InpHTF, 1);
   double htfClose2 = iClose(_Symbol, InpHTF, 2);
   bool htfBullish  = (htfClose1 > htfClose2);
   
   double w1Close1  = iClose(_Symbol, p1, 1);
   double w1Close2  = iClose(_Symbol, p1, 2);
   bool w1Bullish   = (w1Close1 > w1Close2);
   
   double d1Close1  = iClose(_Symbol, p2, 1);
   double d1Close2  = iClose(_Symbol, p2, 2);
   bool d1Bullish   = (d1Close1 > d1Close2);
   
   bool hasConfluence = (w1Bullish == htfBullish) || (d1Bullish == htfBullish);

   return htfBullish && hasConfluence;
}

//+------------------------------------------------------------------+
void DrawBiasBackground(bool bullish)
{
   ObjectDelete(0, OBJ_BG);
   // Span visible history (200 bars back) to far future (200 bars forward)
   datetime t1 = iTime(_Symbol, Period(), 200);
   datetime t2 = iTime(_Symbol, Period(), 0) + PeriodSeconds(Period()) * 200;
   double   hi = iHigh(_Symbol, Period(), iHighest(_Symbol, Period(), MODE_HIGH, 200, 0)) * 2.0;
   double   lo = iLow(_Symbol,  Period(), iLowest(_Symbol,  Period(), MODE_LOW,  200, 0)) * 0.5;
   ObjectCreate(0, OBJ_BG, OBJ_RECTANGLE, 0, t1, hi, t2, lo);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_COLOR,  bullish ? clrDarkGreen : clrDarkRed);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_FILL,   true);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_BACK,   true);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_WIDTH,  1);
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
int CalcStrength(bool isBuy, bool hasFVGorMSS)
{
   // BB only = 1 (Moderate), SMC sweep+FVG+MSS = 2 (Strong)
   // Boosted to 3 (High Probability) at retest if strong candle pattern fires
   return hasFVGorMSS ? 2 : 1;
}

//+------------------------------------------------------------------+
void DrawHLine(string name, double price, color clr, ENUM_LINE_STYLE style)
{
   ObjectDelete(0, name);
   ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE, style);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
}

//+------------------------------------------------------------------+
void DrawLevels(double entry, double sl, double tp1, double tp2, double tp3, bool isBuy)
{
   color entryClr = (InpTradingMode == "SWING") ? clrWhite : clrCyan;

   DrawHLine("BG_SL_LINE",    sl,    clrRed,       STYLE_DASH);
   DrawHLine("BG_TP1_LINE",   tp1,   clrLimeGreen, STYLE_DASH);
   DrawHLine("BG_TP2_LINE",   tp2,   clrLimeGreen, STYLE_DASH);
   DrawHLine("BG_TP3_LINE",   tp3,   clrLimeGreen, STYLE_DASH);
   DrawHLine("BG_ENTRY_LINE", entry, entryClr,     STYLE_DASH);
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
void DrawLogo()
{
   string logoRes = "\\Images\\BLUEGATE\\logo.png";

   // Panel logo — top-left corner, above the mode tag
   if(ObjectFind(0, "BG_LogoPanel") < 0)
   {
      ObjectCreate(0, "BG_LogoPanel", OBJ_BITMAP_LABEL, 0, 0, 0);
      ObjectSetInteger(0, "BG_LogoPanel", OBJPROP_CORNER,     CORNER_LEFT_UPPER);
      ObjectSetInteger(0, "BG_LogoPanel", OBJPROP_XDISTANCE,  10);
      ObjectSetInteger(0, "BG_LogoPanel", OBJPROP_YDISTANCE,  10);
      ObjectSetInteger(0, "BG_LogoPanel", OBJPROP_XSIZE,      80);
      ObjectSetInteger(0, "BG_LogoPanel", OBJPROP_YSIZE,      80);
      ObjectSetString(0,  "BG_LogoPanel", OBJPROP_BMPFILE,    logoRes);
      ObjectSetInteger(0, "BG_LogoPanel", OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, "BG_LogoPanel", OBJPROP_HIDDEN,     true);
   }

   // Watermark — center of chart, behind candles
   if(ObjectFind(0, "BG_LogoWatermark") < 0)
   {
      int cx = (int)(ChartGetInteger(0, CHART_WIDTH_IN_PIXELS)  / 2) - 75;
      int cy = (int)(ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS) / 2) - 75;
      ObjectCreate(0, "BG_LogoWatermark", OBJ_BITMAP_LABEL, 0, 0, 0);
      ObjectSetInteger(0, "BG_LogoWatermark", OBJPROP_CORNER,     CORNER_LEFT_UPPER);
      ObjectSetInteger(0, "BG_LogoWatermark", OBJPROP_XDISTANCE,  cx);
      ObjectSetInteger(0, "BG_LogoWatermark", OBJPROP_YDISTANCE,  cy);
      ObjectSetInteger(0, "BG_LogoWatermark", OBJPROP_XSIZE,      150);
      ObjectSetInteger(0, "BG_LogoWatermark", OBJPROP_YSIZE,      150);
      ObjectSetString(0,  "BG_LogoWatermark", OBJPROP_BMPFILE,    logoRes);
      ObjectSetInteger(0, "BG_LogoWatermark", OBJPROP_BACK,       true);
      ObjectSetInteger(0, "BG_LogoWatermark", OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, "BG_LogoWatermark", OBJPROP_HIDDEN,     true);
   }
}

//+------------------------------------------------------------------+
void DrawUIPanel(bool signal, bool isBuy, double entry, double sl, int strength, string strategy)
{
   DrawLogo();

   // Mode Tag — sits below the 80px panel logo
   ObjectCreate(0, "BG_ModeTag", OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, "BG_ModeTag", OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, "BG_ModeTag", OBJPROP_XDISTANCE, 10);
   ObjectSetInteger(0, "BG_ModeTag", OBJPROP_YDISTANCE, 100);
   ObjectSetString(0, "BG_ModeTag", OBJPROP_TEXT, "Mode: " + InpTradingMode);
   ObjectSetInteger(0, "BG_ModeTag", OBJPROP_COLOR, clrGold);
   ObjectSetInteger(0, "BG_ModeTag", OBJPROP_FONTSIZE, 12);

   // Signal Panel
   ObjectCreate(0, "BG_SignalPanel", OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, "BG_SignalPanel", OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, "BG_SignalPanel", OBJPROP_XDISTANCE, 10);
   ObjectSetInteger(0, "BG_SignalPanel", OBJPROP_YDISTANCE, 120);
   
   if(signal)
   {
      string text = StringFormat("Signal Panel (%s | %.5f | %.5f | %d | %s | %s)",
                                 isBuy ? "BUY" : "SELL", entry, sl, strength, strategy, InpTradingMode);
      ObjectSetString(0, "BG_SignalPanel", OBJPROP_TEXT, text);
      ObjectSetInteger(0, "BG_SignalPanel", OBJPROP_COLOR, isBuy ? clrLime : clrRed);
   }
   else if (g_setup.active)
   {
      ObjectSetString(0, "BG_SignalPanel", OBJPROP_TEXT, "Signal Panel: WAITING FOR RETEST...");
      ObjectSetInteger(0, "BG_SignalPanel", OBJPROP_COLOR, clrOrange);
   }
   else
   {
      ObjectSetString(0, "BG_SignalPanel", OBJPROP_TEXT, "Signal Panel: WAITING FOR SETUP...");
      ObjectSetInteger(0, "BG_SignalPanel", OBJPROP_COLOR, clrGray);
   }
   ObjectSetInteger(0, "BG_SignalPanel", OBJPROP_FONTSIZE, 10);
}
