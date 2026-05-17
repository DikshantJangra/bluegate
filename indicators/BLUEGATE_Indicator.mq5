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

//--- Background bias objects
string OBJ_BG = "BG_HTF_Bias";

//+------------------------------------------------------------------+
int OnInit()
{
   g_swing.Init(_Symbol, Period());
   g_liq.Init(_Symbol, Period(), 10);
   g_fvg.Init(_Symbol, Period(), true);
   g_mss.Init(_Symbol, Period(), &g_swing);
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
   // Remove FVG/BB drawn objects
   ObjectsDeleteAll(0, "BG_FVG_");
   ObjectsDeleteAll(0, "BG_BB_");
   ObjectsDeleteAll(0, "BG_SL_");
   ObjectsDeleteAll(0, "BG_TP_");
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
   // Only process on new bar
   if(time[rates_total - 1] == g_lastBarTime) return rates_total;
   g_lastBarTime = time[rates_total - 1];

   // --- ATR volume filter ---
   double atr[1];
   if(CopyBuffer(g_atrHandle, 0, 1, 1, atr) < 1) return rates_total;
   double candleRange = iHigh(_Symbol, Period(), 1) - iLow(_Symbol, Period(), 1);
   if(candleRange < atr[0] * InpATRMultiplier) return rates_total;

   // --- HTF Bias ---
   bool htfBullish = HTFBias();
   DrawBiasBackground(htfBullish);

   // --- Update modules ---
   g_swing.Update();
   g_liq.Update();
   g_fvg.Update();
   g_mss.Update();
   RegisterOrderBlocks(atr[0]);
   g_bb.Update();

   // --- SMC Model: Sweep → FVG → MSS ---
   double sweptLevel = 0;
   bool   signal     = false;
   bool   isBuy      = false;
   double entry = 0, sl = 0, tp1 = 0, tp2 = 0, tp3 = 0;
   int    strength   = 0;
   string strategy   = "";

   if(htfBullish && (InpStrategyFilter == "ALL" || InpStrategyFilter == "SMC"))
   {
      if(g_liq.SellSideSweep(sweptLevel))
      {
         g_mss.ArmBullishMSS();
      }
      if(g_mss.BullishMSS() && g_fvg.HasActiveFVG(FVG_BULL))
      {
         isBuy    = true;
         signal   = true;
         entry    = g_fvg.NearestEntry(FVG_BULL);
         sl       = iLow(_Symbol, Period(), 1) - 5 * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
         strategy = "SMC";
         strength = CalcStrength(isBuy, true);
      }
   }

   if(!htfBullish && (InpStrategyFilter == "ALL" || InpStrategyFilter == "SMC"))
   {
      if(g_liq.BuySideSweep(sweptLevel))
      {
         g_mss.ArmBearishMSS();
      }
      if(g_mss.BearishMSS() && g_fvg.HasActiveFVG(FVG_BEAR))
      {
         isBuy    = false;
         signal   = true;
         entry    = g_fvg.NearestEntry(FVG_BEAR);
         sl       = iHigh(_Symbol, Period(), 1) + 5 * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
         strategy = "SMC";
         strength = CalcStrength(isBuy, true);
      }
   }

   // --- Breaker Block Model ---
   if(!signal && (InpStrategyFilter == "ALL" || InpStrategyFilter == "BREAKER"))
   {
      double bbEntry = 0, bbSL = 0;
      if(htfBullish && g_bb.BullishBreakerTriggered(bbEntry, bbSL))
      {
         isBuy    = true;
         signal   = true;
         entry    = bbEntry;
         sl       = bbSL;
         strategy = "BREAKER";
         strength = CalcStrength(isBuy, false);
      }
      else if(!htfBullish && g_bb.BearishBreakerTriggered(bbEntry, bbSL))
      {
         isBuy    = false;
         signal   = true;
         entry    = bbEntry;
         sl       = bbSL;
         strategy = "BREAKER";
         strength = CalcStrength(isBuy, false);
      }
   }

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

   // --- Draw levels ---
   DrawLevels(entry, sl, tp1, tp2, tp3, isBuy);

   // --- Write GlobalVariables ---
   ulong sigID = (ulong)TimeCurrent();
   GlobalVariableSet("BG_Signal_ID",   (double)sigID);
   GlobalVariableSet("BG_Signal_Type", isBuy ? 1.0 : -1.0);
   GlobalVariableSet("BG_Entry",       entry);
   GlobalVariableSet("BG_SL",          sl);
   GlobalVariableSet("BG_TP1",         tp1);
   GlobalVariableSet("BG_TP2",         tp2);
   GlobalVariableSet("BG_TP3",         tp3);
   GlobalVariableSet("BG_Strength",    (double)strength);
   GlobalVariableSet("BG_Strategy",    strategy == "SMC" ? 1.0 : 2.0);
   GlobalVariableSet("BG_Mode",        InpTradingMode == "SWING" ? 1.0 : (InpTradingMode == "INTRADAY" ? 2.0 : 3.0));

   g_lastSignalID = sigID;

   // --- Alert ---
   if(InpAlertsEnabled)
   {
      string dir      = isBuy ? "BUY LIMIT" : "SELL LIMIT";
      string strLabel = strength == 3 ? "HIGH PROBABILITY" : (strength == 2 ? "STRONG" : "MODERATE");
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
   double htfClose = iClose(_Symbol, InpHTF, 1);
   double htfOpen  = iOpen(_Symbol,  InpHTF, 1);
   // Simple: monthly close > open = bullish bias
   return (htfClose > htfOpen);
}

//+------------------------------------------------------------------+
void DrawBiasBackground(bool bullish)
{
   ObjectDelete(0, OBJ_BG);
   ObjectCreate(0, OBJ_BG, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_XDISTANCE,  0);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_YDISTANCE,  0);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_XSIZE,      200);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_YSIZE,      20);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_BGCOLOR,    bullish ? clrDarkGreen : clrDarkRed);
   ObjectSetString(0,  OBJ_BG, OBJPROP_TEXT,       bullish ? " HTF: BULLISH" : " HTF: BEARISH");
   ObjectSetInteger(0, OBJ_BG, OBJPROP_COLOR,      clrWhite);
   ObjectSetInteger(0, OBJ_BG, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
int CalcStrength(bool isBuy, bool hasFVGorMSS)
{
   int score = 1;
   if(hasFVGorMSS) score++;
   CANDLE_PATTERN pat = g_candle.Detect(1);
   bool candleConfirm = isBuy ? (pat == CP_HAMMER || pat == CP_BULL_ENGULF || pat == CP_MORNING_STAR)
                               : (pat == CP_SHOOTING_STAR || pat == CP_BEAR_ENGULF || pat == CP_EVENING_STAR);
   if(candleConfirm) score++;
   return MathMin(score, 3);
}

//+------------------------------------------------------------------+
void DrawLevels(double entry, double sl, double tp1, double tp2, double tp3, bool isBuy)
{
   datetime t0 = iTime(_Symbol, Period(), 0);
   datetime t1 = t0 + PeriodSeconds(Period()) * 50;

   auto DrawLine = [](string name, double price, color clr, ENUM_LINE_STYLE style)
   {
      ObjectDelete(0, name);
      ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      ObjectSetInteger(0, name, OBJPROP_STYLE, style);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   };

   DrawLine("BG_SL_LINE",  sl,   clrRed,        STYLE_DASH);
   DrawLine("BG_TP1_LINE", tp1,  clrLimeGreen,  STYLE_DASH);
   DrawLine("BG_TP2_LINE", tp2,  clrLimeGreen,  STYLE_DASH);
   DrawLine("BG_TP3_LINE", tp3,  clrLimeGreen,  STYLE_DASH);
   DrawLine("BG_ENTRY_LINE", entry, clrDodgerBlue, STYLE_SOLID);
   ChartRedraw(0);
}
