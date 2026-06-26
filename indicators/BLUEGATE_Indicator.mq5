//+------------------------------------------------------------------+
//| BLUEGATE_Indicator.mq5                                          |
//| SMC Indicator — Analysis only. Writes signals to GlobalVars.    |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   1
//--- EMA21 plot
#property indicator_label1  "EMA21"
#property indicator_type1   DRAW_COLOR_LINE
#property indicator_color1  C'0,230,118', C'255,45,85', C'142,142,147' // Green, Red, Gray
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

#resource "\\Images\\BLUEGATE\\logo.bmp"

#include "../core/SwingStructure.mqh"
#include "../core/LiquiditySweep.mqh"
#include "../core/FVG.mqh"
#include "../core/MSS.mqh"
#include "../core/BreakerBlock.mqh"
#include "../core/CandleFilter.mqh"
#include "../core/Dashboard.mqh"
#include "../core/PremiumDiscount.mqh"

//--- Inputs
input string           InpStrategyFilter  = "ALL";      // Strategy Filter: ALL | SMC | BREAKER
input string           InpTradingMode     = "INTRADAY"; // Default Trading Mode: SWING | INTRADAY | SCALP
input int              InpMinStrength     = 2;          // Signal Strength Filter (1=Low,2=Med,3=High)
input bool             InpAlertsEnabled   = true;       // Push Alerts On/Off
input int              InpATRPeriod       = 14;         // ATR Period (Volume Filter)
input double           InpATRMultiplier   = 1.0;        // Min ATR multiplier for valid candle
input ENUM_TIMEFRAMES  InpHTF             = PERIOD_MN1; // HTF Bias Timeframe (Default for SWING)
input string           InpSignalPrefix    = "BG_";      // Signal GlobalVariable Prefix
input double           InpTPMultiplier    = 3.0;        // TP3 as multiple of SL distance (1:3 RR)

//--- Internal state
CSwingStructure  g_swing;
CLiquiditySweep  g_liq;
CFVG             g_fvg;
CMSS             g_mss;
CBreakerBlock    g_bb;
CCandleFilter    g_candle;

int    g_atrHandle;
int    g_maHandle   = INVALID_HANDLE;
int    g_rsiHandle  = INVALID_HANDLE;
int    g_macdHandle = INVALID_HANDLE;

// HTF EMA20 handles for each mode
int    g_htfEmaScalp  = INVALID_HANDLE;  // H1 EMA20 for SCALP bias
int    g_htfEmaIntra1 = INVALID_HANDLE;  // H4 EMA20 for INTRADAY bias
int    g_htfEmaIntra2 = INVALID_HANDLE;  // H1 EMA20 for INTRADAY secondary
int    g_htfEmaSwing1 = INVALID_HANDLE;  // W1 EMA20 for SWING bias
int    g_htfEmaSwing2 = INVALID_HANDLE;  // D1 EMA20 for SWING secondary

double g_maBuffer[];
double g_maColorBuffer[];

ulong  g_lastSignalID = 0;
datetime g_lastBarTime = 0;
string g_prefix;

// Global state variables for live-updates
ENUM_TRADING_MODE g_tradingMode;
bool              g_resetCalc = false;
bool              g_historyScanned = false;
datetime          g_lastTickTime = 0;
datetime          g_lastServerTime = 0;

// Toast notification state
#define TOAST_PFX  "BG_NOTIFY_"
#define TOAST_W    250
#define TOAST_H    170
#define TOAST_X    14    // px from right edge of chart
#define TOAST_Y    80    // px from top of chart
datetime g_toastShownAt = 0;
bool     g_toastActive  = false;

struct PendingSetup {
   bool active;
   bool isBuy;
   double entry;
   double sl;
   string strategy;
   int strength;
};

struct ActiveSignalState {
   bool   active;
   bool   isBuy;
   double entry;
   double sl;
   double tp1;
   double tp2;
   double tp3;
   int    strength;
   string strategy;
   string tf;
};

PendingSetup      g_setup;
ActiveSignalState g_activeSignal;
CDashboard   g_dash;
CPremiumDiscount g_pd;

//--- Background bias objects
string OBJ_BG = "BG_HTF_Bias";

//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+
int OnInit()
{
   g_prefix = InpSignalPrefix + _Symbol + "_";

   // Initialize active mode from inputs
   if(InpTradingMode == "SWING")
      g_tradingMode = MODE_SWING;
   else if(InpTradingMode == "SCALP")
      g_tradingMode = MODE_SCALP;
   else
      g_tradingMode = MODE_INTRADAY;

   g_swing.Init(_Symbol, Period());
   g_liq.Init(_Symbol, Period(), 10);
   g_fvg.Init(_Symbol, Period(), true);
   g_mss.Init(_Symbol, Period());
   g_bb.Init(_Symbol, Period(), true);
   g_candle.Init(_Symbol, Period());
   g_pd.Init(_Symbol, Period());

   g_atrHandle = iATR(_Symbol, Period(), InpATRPeriod);
   if(g_atrHandle == INVALID_HANDLE) { Print("ATR init failed"); return INIT_FAILED; }

   g_maHandle   = iMA(_Symbol, Period(), 21, 0, MODE_EMA, PRICE_CLOSE);
   g_rsiHandle  = iRSI(_Symbol, Period(), 14, PRICE_CLOSE);
   g_macdHandle = iMACD(_Symbol, Period(), 12, 26, 9, PRICE_CLOSE);
   if(g_maHandle   == INVALID_HANDLE) { Print("MA handle failed");   return INIT_FAILED; }
   if(g_rsiHandle  == INVALID_HANDLE) { Print("RSI handle failed");  return INIT_FAILED; }
   if(g_macdHandle == INVALID_HANDLE) { Print("MACD handle failed"); return INIT_FAILED; }

   // HTF EMA20 handles (robust bias calculation)
   g_htfEmaScalp  = iMA(_Symbol, PERIOD_H1,  20, 0, MODE_EMA, PRICE_CLOSE);
   g_htfEmaIntra1 = iMA(_Symbol, PERIOD_H4,  20, 0, MODE_EMA, PRICE_CLOSE);
   g_htfEmaIntra2 = iMA(_Symbol, PERIOD_H1,  20, 0, MODE_EMA, PRICE_CLOSE);
   g_htfEmaSwing1 = iMA(_Symbol, PERIOD_W1,  20, 0, MODE_EMA, PRICE_CLOSE);
   g_htfEmaSwing2 = iMA(_Symbol, PERIOD_D1,  20, 0, MODE_EMA, PRICE_CLOSE);
   if(g_htfEmaScalp  == INVALID_HANDLE) { Print("HTF SCALP EMA init failed");  return INIT_FAILED; }
   if(g_htfEmaIntra1 == INVALID_HANDLE) { Print("HTF INTRA H4 EMA init failed"); return INIT_FAILED; }
   if(g_htfEmaSwing1 == INVALID_HANDLE) { Print("HTF SWING W1 EMA init failed"); return INIT_FAILED; }

   // Setup dynamic coloring EMA21 buffers
   SetIndexBuffer(0, g_maBuffer, INDICATOR_DATA);
   SetIndexBuffer(1, g_maColorBuffer, INDICATOR_COLOR_INDEX);
   PlotIndexSetString(0, PLOT_LABEL, "EMA21");

   // Seed swing/liq from history
   g_liq.ScanLevels(200);

   // Configure MT5 Chart Aesthetics
   ChartSetInteger(0, CHART_COLOR_BACKGROUND,  C'10,10,12'); // Carbon Slate Black
   ChartSetInteger(0, CHART_COLOR_FOREGROUND,  C'255,255,255');
   ChartSetInteger(0, CHART_COLOR_CHART_UP,    C'0,230,118'); // Bullish green
   ChartSetInteger(0, CHART_COLOR_CHART_DOWN,  C'255,45,85');  // Bearish red
   ChartSetInteger(0, CHART_COLOR_CANDLE_BULL, C'0,230,118');
   ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR, C'255,45,85');
   ChartSetInteger(0, CHART_COLOR_GRID,        C'28,28,34');
   ChartSetInteger(0, CHART_SHOW_GRID,         false);
   ChartSetInteger(0, CHART_MODE,              CHART_CANDLES);
   ChartSetInteger(0, CHART_SHIFT,             true);
   ChartSetDouble(0,  CHART_SHIFT_SIZE,        22.0);

   g_lastTickTime = TimeLocal();
   g_lastServerTime = TimeCurrent();

   if(MQLInfoInteger(MQL_TESTER)) return INIT_SUCCEEDED;

   ChartIndicatorAdd(0, 1, g_rsiHandle);
   ChartIndicatorAdd(0, 2, g_macdHandle);
   DrawLogo();
   
   g_dash.Init();
   g_dash.SetMode(g_tradingMode);
   
   EventSetMillisecondTimer(20);

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(g_atrHandle);
   IndicatorRelease(g_maHandle);
   IndicatorRelease(g_rsiHandle);
   IndicatorRelease(g_macdHandle);
   if(g_htfEmaScalp  != INVALID_HANDLE) IndicatorRelease(g_htfEmaScalp);
   if(g_htfEmaIntra1 != INVALID_HANDLE) IndicatorRelease(g_htfEmaIntra1);
   if(g_htfEmaIntra2 != INVALID_HANDLE) IndicatorRelease(g_htfEmaIntra2);
   if(g_htfEmaSwing1 != INVALID_HANDLE) IndicatorRelease(g_htfEmaSwing1);
   if(g_htfEmaSwing2 != INVALID_HANDLE) IndicatorRelease(g_htfEmaSwing2);
   if(MQLInfoInteger(MQL_TESTER)) return;

   g_dash.Cleanup();
   g_pd.Cleanup();
   ObjectDelete(0, OBJ_BG);
   ObjectDelete(0, "BG_LogoPanel");
   ObjectDelete(0, "BG_LogoWatermark");
   ObjectDelete(0, "BG_ModeTag");
   ObjectDelete(0, "BG_SignalPanel");
   ObjectDelete(0, "BG_CandleTimer");
   ObjectDelete(0, "BG_Heartbeat");
   
   ObjectsDeleteAll(0, "BG_FVG_");
   ObjectsDeleteAll(0, "BG_BB_");
   ObjectsDeleteAll(0, "BG_SL_");
   ObjectsDeleteAll(0, "BG_TP_");
   ObjectsDeleteAll(0, "BG_HIST_");
   ObjectsDeleteAll(0, "BG_ARW_");
   ObjectsDeleteAll(0, "BG_LQFC_");
   ObjectsDeleteAll(0, "BG_LQSW_");
   ObjectsDeleteAll(0, "BG_PD_");
   ObjectsDeleteAll(0, "BG_SR_");
   ObjectsDeleteAll(0, "BG_LEVEL_");
   DismissToast();
}

//+------------------------------------------------------------------+
//| OnTimer                                                          |
//+------------------------------------------------------------------+
void OnTimer()
{
   // Update dashboard blinking pulses
   g_dash.Tick();

   // Real-time Candle Countdown Timer
   {
      datetime currentBarTime = iTime(_Symbol, Period(), 0);
      datetime nextBarTime = currentBarTime + PeriodSeconds(Period());
      datetime estimatedServerTime = g_lastServerTime + (TimeLocal() - g_lastTickTime);
      int secondsLeft = (int)(nextBarTime > estimatedServerTime ? nextBarTime - estimatedServerTime : 0);
      string timerText = "";
      if(secondsLeft >= 3600)
         timerText = StringFormat("Candle: %dh %dm %ds", secondsLeft / 3600, (secondsLeft % 3600) / 60, secondsLeft % 60);
      else if(secondsLeft >= 60)
         timerText = StringFormat("Candle: %dm %ds", secondsLeft / 60, secondsLeft % 60);
      else
         timerText = StringFormat("Candle: %ds", secondsLeft);
      UpdateCandleTimer(timerText);
   }

   if(MQLInfoInteger(MQL_TESTER)) return;

   // Auto-dismiss toast notification after 15 seconds
   if(g_toastActive && (TimeCurrent() - g_toastShownAt) > 15)
      DismissToast();

   // --- LIVE TIMER UPDATES: runs every 20ms regardless of tick frequency ---
   // This is what makes mode switches and HTF bias updates INSTANT.

   // If history hasn't been scanned yet (e.g. after mode switch), try now
   if(!g_historyScanned && g_atrHandle != INVALID_HANDLE)
   {
      if(ScanHistory(300))
      {
         g_historyScanned = true;
         UpdateSupportResistance();
      }
      // Don't block — just try each timer tick until it succeeds
   }

   // If history is ready, refresh HTF Bias + Market Structure every timer cycle
   // NOTE: We do NOT call g_swing.Update() here — that only runs from ScanHistory/OnCalculate
   // We only READ the swing state that OnCalculate last computed.
   if(g_historyScanned)
   {
      int htfBias = HTFBias();
      DrawBiasBackground(htfBias);

      bool isHH    = g_swing.IsHigherHigh();
      bool isLL    = g_swing.IsLowerLow();
      bool bosUp   = g_swing.IsBreakOfStructure(ORDER_TYPE_BUY);
      bool bosDown = g_swing.IsBreakOfStructure(ORDER_TYPE_SELL);

      double spreadPips = (double)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
      int    digits     = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
      if(digits == 3 || digits == 5) spreadPips /= 10.0;
      double atrVal = iATRValShift(1);

      g_dash.UpdateStructure(isHH, isLL, bosUp, bosDown, htfBias > 0,
                             g_pd.RangeHigh(), g_pd.RangeLow(), g_pd.Equilibrium(),
                             atrVal, spreadPips);
   }
}

//+------------------------------------------------------------------+
//| OnCalculate                                                      |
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
   // Synchronize last tick times
   g_lastTickTime = TimeLocal();
   g_lastServerTime = TimeCurrent();

   // Initial load: reset state
   if(prev_calculated == 0)
   {
      g_historyScanned      = false;
      g_activeSignal.active = false;
      g_setup.active        = false;
      ObjectsDeleteAll(0, "BG_LEVEL_");
      ObjectsDeleteAll(0, "BG_ARW_");
      ObjectsDeleteAll(0, "BG_SR_");
      g_lastBarTime = 0;
   }

   // Self-heal: bootstrap the history scan here too, so signal generation never
   // depends solely on OnTimer firing. If the millisecond timer stalls on a busy
   // terminal, OnCalculate would otherwise return 0 forever — silent, no error,
   // no signals on any pair. Attempt the scan inline each tick until it succeeds.
   if(!g_historyScanned && g_atrHandle != INVALID_HANDLE)
   {
      if(ScanHistory(300))
      {
         g_historyScanned = true;
         UpdateSupportResistance();
      }
   }

   // Gate: if the scan still hasn't completed (data not yet loaded), skip this tick
   if(!g_historyScanned) return 0;


   // Run tick-based active signal invalidations
   CheckSignalInvalidation();
   
   // Run tick-based re-entry checks
   CheckReentry();

   // Process setups on new bar closes only
   if(time[rates_total - 1] == g_lastBarTime) return rates_total;
   g_lastBarTime = time[rates_total - 1];

   // Draw verified Support & Resistance zones
   UpdateSupportResistance();

   // --- Fill EMA21 buffer with trend-following colors ---
   {
      int limit = (prev_calculated == 0) ? rates_total : rates_total - prev_calculated + 1;
      double tmp[];
      int copied = CopyBuffer(g_maHandle, 0, 0, limit, tmp);
      if(copied > 0)
      {
         for(int i = 0; i < copied; i++)
         {
            int idx = rates_total - 1 - i;
            g_maBuffer[idx] = tmp[i];
            
            double closeVal = close[idx];
            double maVal = tmp[i];
            double prevMaVal = (i + 1 < copied) ? tmp[i + 1] : maVal;
            
            // Bullish Trend: Price above EMA and EMA is flat or rising
            if(closeVal > maVal && maVal >= prevMaVal)
               g_maColorBuffer[idx] = 0.0; // Green
            // Bearish Trend: Price below EMA and EMA is flat or falling
            else if(closeVal < maVal && maVal <= prevMaVal)
               g_maColorBuffer[idx] = 1.0; // Red
            // Flat Trend
            else
               g_maColorBuffer[idx] = 2.0; // Gray
         }
      }
   }

   // --- ATR volume filter ---
   double atrVal = iATRVal();
   if(atrVal <= 0) return 0;
   double candleRange = iHigh(_Symbol, Period(), 1) - iLow(_Symbol, Period(), 1);
   bool passesATR = (candleRange >= atrVal * InpATRMultiplier);

   // --- HTF Bias ---
   int htfBias = HTFBias();
   DrawBiasBackground(htfBias);

   // --- Premium/Discount Zone ---
   g_pd.Update(g_tradingMode == MODE_SWING ? PERIOD_D1 : PERIOD_H4);
   g_pd.Draw(g_dash.IsPDVisible());

   // --- Update modules ---
   g_swing.Update();
   g_liq.Update(g_dash.IsLiqVisible());
   
   // Register swing pivots as additional liquidity targets
   double swSH = g_swing.LastSwingHigh();
   double swSL = g_swing.LastSwingLow();
   if(swSH > 0) g_liq.RegisterLevel(swSH, iTime(_Symbol, Period(), 2), true);
   if(swSL > 0) g_liq.RegisterLevel(swSL, iTime(_Symbol, Period(), 2), false);

   g_fvg.Update(g_dash.IsFVGVisible(), atrVal);
   g_mss.Update(g_swing.LastSwingHigh(), g_swing.LastSwingLow());
   RegisterOrderBlocks(atrVal);
   g_bb.Update(g_dash.IsOBVisible());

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
                   entry    = iClose(_Symbol, Period(), 1);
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
                   entry    = iClose(_Symbol, Period(), 1);
                   sl       = g_setup.sl;
                   strategy = g_setup.strategy;
                   strength = (strongPat && g_setup.strength == 2) ? 3 : g_setup.strength;
                   g_setup.active = false;
               }
           }
           else if(pHigh >= g_setup.sl) g_setup.active = false; // invalidated
       }
   }

   // Scan for new signals
   if(!signal && passesATR && htfBias > 0 && (InpStrategyFilter == "ALL" || InpStrategyFilter == "SMC"))
   {
      if(g_liq.SellSideSweep(sweptLevel, atrVal, g_dash.IsSweepVisible()))
      {
         g_mss.ArmBullishMSS(iLow(_Symbol, Period(), 1), iTime(_Symbol, Period(), 1), g_swing.LastSwingHigh(), atrVal);
      }
      if(g_mss.IsBullMSSConfirmed() && g_fvg.HasActiveFVG(FVG_BULL, g_mss.GetBullSweepTime()))
      {
         double fvgMid    = g_fvg.NearestEntry(FVG_BULL, g_mss.GetBullSweepTime());
         double obProx    = GetOBProximalEdge(true, 1);
         double calcEntry = (obProx > fvgMid && obProx != 0) ? obProx : fvgMid;
         double calcSL    = g_mss.GetSweepLow() - 5 * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
         
         if(g_tradingMode == MODE_SCALP || g_tradingMode == MODE_INTRADAY)
         {
            isBuy    = true;
            signal   = true;
            entry    = calcEntry;
            sl       = calcSL;
            strategy = "SMC";
            strength = CalcStrength(true, true);
         }
         else
         {
            g_setup.active   = true;
            g_setup.isBuy    = true;
            g_setup.entry    = calcEntry;
            g_setup.sl       = calcSL;
            g_setup.strategy = "SMC";
            g_setup.strength = CalcStrength(true, true);
         }
         g_mss.ResetBullish();
      }
   }

   if(!signal && passesATR && htfBias < 0 && (InpStrategyFilter == "ALL" || InpStrategyFilter == "SMC"))
   {
      if(g_liq.BuySideSweep(sweptLevel, atrVal, g_dash.IsSweepVisible()))
      {
         g_mss.ArmBearishMSS(iHigh(_Symbol, Period(), 1), iTime(_Symbol, Period(), 1), g_swing.LastSwingLow(), atrVal);
      }
      if(g_mss.IsBearMSSConfirmed() && g_fvg.HasActiveFVG(FVG_BEAR, g_mss.GetBearSweepTime()))
      {
         double fvgMid    = g_fvg.NearestEntry(FVG_BEAR, g_mss.GetBearSweepTime());
         double obProx    = GetOBProximalEdge(false, 1);
         double calcEntry = (obProx < fvgMid && obProx != 0) ? obProx : fvgMid;
         double calcSL    = g_mss.GetSweepHigh() + 5 * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
         
         if(g_tradingMode == MODE_SCALP || g_tradingMode == MODE_INTRADAY)
         {
            isBuy    = false;
            signal   = true;
            entry    = calcEntry;
            sl       = calcSL;
            strategy = "SMC";
            strength = CalcStrength(false, true);
         }
         else
         {
            g_setup.active   = true;
            g_setup.isBuy    = false;
            g_setup.entry    = calcEntry;
            g_setup.sl       = calcSL;
            g_setup.strategy = "SMC";
            g_setup.strength = CalcStrength(false, true);
         }
         g_mss.ResetBearish();
      }
   }

   // --- Breaker Block Model ---
   if(!signal && !g_setup.active && passesATR && (InpStrategyFilter == "ALL" || InpStrategyFilter == "BREAKER"))
   {
      double bbEntry = 0, bbSL = 0;
      if(g_bb.BullishBreakerTriggered(bbEntry, bbSL))
      {
         if(g_tradingMode == MODE_SCALP || g_tradingMode == MODE_INTRADAY)
         {
            isBuy    = true;
            signal   = true;
            entry    = bbEntry;
            sl       = bbSL;
            strategy = htfBias > 0 ? "BREAKER" : "BREAKER (Reversal)";
            strength = CalcStrength(true, false);
         }
         else
         {
            g_setup.active   = true;
            g_setup.isBuy    = true;
            g_setup.entry    = bbEntry;
            g_setup.sl       = bbSL;
            g_setup.strategy = htfBias > 0 ? "BREAKER" : "BREAKER (Reversal)";
            g_setup.strength = CalcStrength(true, false);
         }
      }
      else if(g_bb.BearishBreakerTriggered(bbEntry, bbSL))
      {
         if(g_tradingMode == MODE_SCALP || g_tradingMode == MODE_INTRADAY)
         {
            isBuy    = false;
            signal   = true;
            entry    = bbEntry;
            sl       = bbSL;
            strategy = htfBias < 0 ? "BREAKER" : "BREAKER (Reversal)";
            strength = CalcStrength(false, false);
         }
         else
         {
            g_setup.active   = true;
            g_setup.isBuy    = false;
            g_setup.entry    = bbEntry;
            g_setup.sl       = bbSL;
            g_setup.strategy = htfBias < 0 ? "BREAKER" : "BREAKER (Reversal)";
            g_setup.strength = CalcStrength(false, false);
         }
      }
   }

   // --- Dashboard update ---
   if(MQLInfoInteger(MQL_TESTER)) return rates_total;

   double tp1dash = 0, tp2dash = 0, tp3dash = 0;
   if(signal)
   {
      double d = MathAbs(entry - sl);
      tp1dash = isBuy ? entry + d       : entry - d;
      tp2dash = isBuy ? entry + d * 2.0 : entry - d * 2.0;
      tp3dash = isBuy ? entry + d * InpTPMultiplier : entry - d * InpTPMultiplier;
   }
   
   g_dash.UpdateMatrix();
   
   if(signal)
      g_dash.UpdateSignal(true,  isBuy, entry, sl, tp1dash, tp2dash, tp3dash, strength, strategy, false, TFLabel(Period()));
   else if(g_activeSignal.active)
      g_dash.UpdateSignal(true,  g_activeSignal.isBuy, g_activeSignal.entry, g_activeSignal.sl, g_activeSignal.tp1, g_activeSignal.tp2, g_activeSignal.tp3, g_activeSignal.strength, g_activeSignal.strategy, false, g_activeSignal.tf);
   else if(g_setup.active)
      g_dash.UpdateSignal(false, g_setup.isBuy,        g_setup.entry,        g_setup.sl,        0, 0, 0, g_setup.strength, g_setup.strategy,       true,  TFLabel(Period()));
   else
      g_dash.UpdateSignal(false, false,                0,                    0,                 0, 0, 0, 0, "",                     false);

   // Update Market Structure on Dashboard
   bool isHH = g_swing.IsHigherHigh();
   bool isLL = g_swing.IsLowerLow();
   bool bosUp = g_swing.IsBreakOfStructure(ORDER_TYPE_BUY);
   bool bosDown = g_swing.IsBreakOfStructure(ORDER_TYPE_SELL);
   double spreadPips = (double)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   if (digits == 3 || digits == 5) spreadPips = spreadPips / 10.0;

   g_dash.UpdateStructure(isHH, isLL, bosUp, bosDown, htfBias > 0, 
                           g_pd.RangeHigh(), g_pd.RangeLow(), g_pd.Equilibrium(), 
                           atrVal, spreadPips);

   if(!signal || strength < InpMinStrength) return rates_total;

   // --- TP levels (1:1, 1:2, 1:3 RR) ---
   double slDist = MathAbs(entry - sl);
   if(isBuy)
   {
      tp1 = entry + slDist * 1.0;
      tp2 = entry + slDist * 2.0;
      tp3 = entry + slDist * InpTPMultiplier;
   }
   else
   {
      tp1 = entry - slDist * 1.0;
      tp2 = entry - slDist * 2.0;
      tp3 = entry - slDist * InpTPMultiplier;
   }

   // --- Draw primary signal arrow ---
   ulong sigID = (ulong)TimeCurrent();
   string arwName = "BG_ARW_" + IntegerToString((int)sigID);
   datetime arwTime = iTime(_Symbol, Period(), 1);
   double   arwPrice = isBuy ? iLow(_Symbol, Period(), 1) - slDist * 0.3
                              : iHigh(_Symbol, Period(), 1) + slDist * 0.3;
   
   ObjectCreate(0, arwName, OBJ_ARROW, 0, arwTime, arwPrice);
   ObjectSetInteger(0, arwName, OBJPROP_ARROWCODE, isBuy ? 233 : 234);
   ObjectSetInteger(0, arwName, OBJPROP_COLOR,     isBuy ? clrSeaGreen : clrFireBrick);
   ObjectSetInteger(0, arwName, OBJPROP_WIDTH,     3);
   ObjectSetInteger(0, arwName, OBJPROP_BACK,      true);
   ObjectSetInteger(0, arwName, OBJPROP_SELECTABLE, false);

   // --- Draw persistent level lines ---
   DrawPersistantLevels(sigID, entry, sl, tp1, tp2, tp3, isBuy);

   // --- Write GlobalVariables ---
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
   GlobalVariableSet(g_prefix + "Mode",        g_tradingMode == MODE_SWING ? 1.0 : (g_tradingMode == MODE_INTRADAY ? 2.0 : 3.0));

   g_lastSignalID = sigID;

   // Store active signal
   g_activeSignal.active   = true;
   g_activeSignal.isBuy    = isBuy;
   g_activeSignal.entry    = entry;
   g_activeSignal.sl       = sl;
   g_activeSignal.tp1      = tp1;
   g_activeSignal.tp2      = tp2;
   g_activeSignal.tp3      = tp3;
   g_activeSignal.strength = strength;
   g_activeSignal.strategy = strategy;
   g_activeSignal.tf       = TFLabel(Period());

   // --- On-screen toast + mobile + alert ---
   if(InpAlertsEnabled)
   {
      string dir      = isBuy ? "BUY LONG" : "SELL SHORT";
      string strLabel = strength == 3 ? "HIGH PROBABILITY" : (strength == 2 ? "STRONG" : "MODERATE");
      string strat    = strategy == "SMC" ? "Sweep+FVG" : "Breaker Block";
      string tfStr    = TFLabel(Period());
      string modeName = (g_tradingMode == MODE_SWING) ? "SWING" : ((g_tradingMode == MODE_INTRADAY) ? "INTRADAY" : "SCALP");
      
      string msg = StringFormat("BLUEGATE AI [%s]: %s on %s | Entry: %.5f | SL: %.5f | TP1: %.5f | Strength: %s | Strategy: %s | TF: %s",
                                 modeName, dir, _Symbol, entry, sl, tp1, strLabel, strat, tfStr);
      SendNotification(msg);  // Push to MetaTrader mobile app
      Alert(msg);             // MT5 alert dialog popup
      ShowSignalToast(isBuy, entry, sl, tp1, strength, strategy); // On-chart visual popup
   }

   return rates_total;
}

//+------------------------------------------------------------------+
//| Toast Notification Helpers                                        |
//+------------------------------------------------------------------+
void DismissToast()
{
   if(!g_toastActive && ObjectFind(0, TOAST_PFX+"BG") < 0) return;
   ObjectsDeleteAll(0, TOAST_PFX);
   g_toastActive  = false;
   g_toastShownAt = 0;
   ChartRedraw(0);
}

void CreateToastRect(string name, int xFromRight, int y, int w, int h, color bg, color bdr)
{
   ObjectDelete(0, name);
   ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER,       CORNER_RIGHT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,    xFromRight);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,    y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,        w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,        h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,      bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, bdr);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE,  BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE,   false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,       true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER,       20);
}

void CreateToastLabel(string name, int xFromRight, int y, string text, color clr, int fs, ENUM_ANCHOR_POINT anch = ANCHOR_RIGHT_UPPER, string font = "Segoe UI")
{
   ObjectDelete(0, name);
   ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER,    CORNER_RIGHT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, xFromRight);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetString(0,  name, OBJPROP_TEXT,      text);
   ObjectSetInteger(0, name, OBJPROP_COLOR,     clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,  fs);
   ObjectSetString(0,  name, OBJPROP_FONT,      font);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,    anch);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,    true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER,    21);
}

void ShowSignalToast(bool isBuy, double entry, double sl, double tp1, int strength, string strategy)
{
   // Dismiss any existing toast first
   DismissToast();

   int dig    = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   color acc  = isBuy ? C'0,230,118'  : C'255,45,85';
   color bg   = isBuy ? C'4,20,12'    : C'20,4,10';
   color hdr  = isBuy ? C'6,30,18'    : C'30,6,14';
   string dir = isBuy ? "▲  BUY LONG" : "▼  SELL SHORT";
   string stars;
   if(strength >= 3) stars = "★★★★★";
   else if(strength == 2) stars = "★★★☆☆";
   else stars = "★☆☆☆☆";

   string modeName = (g_tradingMode == MODE_SWING) ? "SWING" :
                     (g_tradingMode == MODE_INTRADAY) ? "INTRADAY" : "SCALP";
   string tfStr    = TFLabel(Period());

   // Layout constants
   int rx = TOAST_X;          // right-edge distance for panel
   int ry = TOAST_Y;          // top distance
   int rw = TOAST_W;          // panel width
   int rh = TOAST_H;          // panel height
   int lx = rx + 14;          // label x-anchor from right (right-aligned text, 14px inside panel)

   // --- Panel Layers ---
   CreateToastRect(TOAST_PFX+"BG",    rx,     ry,       rw,   rh,    bg,                  acc);
   CreateToastRect(TOAST_PFX+"TACC",  rx,     ry,       rw,   3,     acc,                 acc);   // Top accent stripe
   CreateToastRect(TOAST_PFX+"HDR",   rx,     ry,       rw,   34,    hdr,                 acc);   // Header bg
   CreateToastRect(TOAST_PFX+"DIV1",  rx,     ry+34,    rw,   1,     acc,                 acc);   // Divider under header
   CreateToastRect(TOAST_PFX+"DIV2",  rx,     ry+108,   rw,   1,     C'30,35,45',         C'30,35,45'); // Divider above footer

   // --- Header Row ---
   CreateToastLabel(TOAST_PFX+"TITLE", lx,     ry+9,   "BLUEGATE AI SIGNAL", C'140,170,200', 8);
   CreateToastLabel(TOAST_PFX+"SYM",   lx,     ry+22,  _Symbol + " | " + modeName + " | " + tfStr, C'90,110,140', 7);

   // --- Direction (large, prominent) ---
   CreateToastLabel(TOAST_PFX+"DIR",   lx,     ry+46,  dir,                         acc,          14);

   // --- Strength stars ---
   CreateToastLabel(TOAST_PFX+"STR",   lx,     ry+70,  "Strength:  " + stars,       clrWhite,     9);

   // --- Prices ---
   CreateToastLabel(TOAST_PFX+"ENT",   lx,     ry+88,  "Entry:    " + DoubleToString(entry, dig), C'200,220,240',  9);
   CreateToastLabel(TOAST_PFX+"SL",    lx,     ry+88,  "",                          C'0,0,0',     1); // spacer
   CreateToastLabel(TOAST_PFX+"SLVAL", lx,     ry+116, "SL:       " + DoubleToString(sl, dig),    C'255,80,80',   9);
   CreateToastLabel(TOAST_PFX+"TP1",   lx,     ry+134, "TP1:      " + DoubleToString(tp1, dig),   C'0,200,100',   9);

   // --- Footer ---
   CreateToastLabel(TOAST_PFX+"STRAT", lx,     ry+154, strategy + " | AUTO-DISMISS 15s",  C'80,100,130', 7);

   g_toastShownAt = TimeCurrent();
   g_toastActive  = true;
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| ScanHistory                                                      |
//+------------------------------------------------------------------+
bool ScanHistory(int lookback)
{
   // Query available bars on chart to prevent permanent lockups
   int availableBars = iBars(_Symbol, Period());
   if(availableBars < 10) 
   {
      PrintFormat("BLUEGATE [ScanHistory]: Not enough bars on chart. Available: %d", availableBars);
      return false;
   }

   lookback = MathMin(lookback, availableBars);

   double atrBuf[];
   ArraySetAsSeries(atrBuf, true);
   int copied = CopyBuffer(g_atrHandle, 0, 0, lookback, atrBuf);
   if(copied <= 0) 
   {
      Print("BLUEGATE [ScanHistory]: Failed to copy ATR buffer.");
      return false;
   }

   lookback = MathMin(lookback, copied);
   if(lookback < 5) 
   {
      Print("BLUEGATE [ScanHistory]: Insufficient copied bars for scan.");
      return false;
   }

   // Re-initialize modules to start with clean history
   g_swing.Init(_Symbol, Period());
   g_fvg.Init(_Symbol, Period(), g_dash.IsFVGVisible());
   g_bb.Init(_Symbol, Period(), g_dash.IsOBVisible());
   g_liq.Init(_Symbol, Period(), 10);
   g_liq.ScanLevels(MathMin(200, lookback));

   // === PASS 1: Chronological swing/FVG/BB scan on EVERY bar ===
   // Must run on all bars so 3-bar pivot detection gets complete swing context.
   for(int i = lookback - 3; i >= 1; i--)
   {
      double atr = atrBuf[i];
      if(atr <= 0) continue;

      // Update swing structure on EVERY bar (not just displacement candles!)
      g_swing.Update(i);

      // Register swing pivots as additional liquidity targets
      double swSH = g_swing.LastSwingHigh();
      double swSL = g_swing.LastSwingLow();
      if(swSH > 0) g_liq.RegisterLevel(swSH, iTime(_Symbol, Period(), i + 1), true);
      if(swSL > 0) g_liq.RegisterLevel(swSL, iTime(_Symbol, Period(), i + 1), false);

      g_fvg.Update(g_dash.IsFVGVisible(), atr, i);
      RegisterOrderBlocksShift(atr, i);
      g_bb.Update(g_dash.IsOBVisible(), i);
   }

   // === PASS 2: Historical arrows — draw only on strong displacement candles ===
   for(int i = lookback - 3; i >= 2; i--)
   {
      double atr = atrBuf[i];
      if(atr <= 0) continue;

      double o = iOpen(_Symbol,  Period(), i);
      double c = iClose(_Symbol, Period(), i);
      double h = iHigh(_Symbol,  Period(), i);
      double l = iLow(_Symbol,   Period(), i);
      if(MathAbs(c - o) < atr * 0.7) continue; // Only draw arrows on strong candles

      bool isBull = (c > o);

      // HTF bias check at this bar
      int bias = HTFBias();
      bool htfBullish = (bias >= 0);

      // Look for a swept swing in the 3-10 bars before this candle
      bool sweptLow = false, sweptHigh = false;
      for(int j = i + 2; j <= i + 10 && j < lookback - 1; j++)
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

      if(isBull && sweptLow && htfBullish)
      {
         string name = "BG_HIST_BUY_" + IntegerToString(i);
         if(ObjectFind(0, name) < 0)
         {
            ObjectCreate(0, name, OBJ_ARROW, 0, iTime(_Symbol, Period(), i), l - atr * 0.5);
            ObjectSetInteger(0, name, OBJPROP_ARROWCODE, 233);
            ObjectSetInteger(0, name, OBJPROP_COLOR,     clrDodgerBlue);
            ObjectSetInteger(0, name, OBJPROP_WIDTH,     2);
            ObjectSetInteger(0, name, OBJPROP_BACK,      true);
            ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         }
      }
      else if(!isBull && sweptHigh && !htfBullish)
      {
         string name = "BG_HIST_SELL_" + IntegerToString(i);
         if(ObjectFind(0, name) < 0)
         {
            ObjectCreate(0, name, OBJ_ARROW, 0, iTime(_Symbol, Period(), i), h + atr * 0.5);
            ObjectSetInteger(0, name, OBJPROP_ARROWCODE, 234);
            ObjectSetInteger(0, name, OBJPROP_COLOR,     clrOrangeRed);
            ObjectSetInteger(0, name, OBJPROP_WIDTH,     2);
            ObjectSetInteger(0, name, OBJPROP_BACK,      true);
            ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         }
      }
   }

   ChartRedraw(0);
   return true;
}

//+------------------------------------------------------------------+
//| GetOBProximalEdge                                                |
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
//| RegisterOrderBlocks                                              |
//+------------------------------------------------------------------+
void RegisterOrderBlocksShift(double atr, int startShift)
{
   for(int i = startShift + 1; i <= startShift + 14; i++)
   {
      double o = iOpen(_Symbol,  Period(), i);
      double c = iClose(_Symbol, Period(), i);
      double range = MathAbs(c - o);
      if(range < atr * InpATRMultiplier) continue;

      bool bullDisplace = (c > o);  // potential bearish OB setup
      bool bearDisplace = (c < o);  // potential bullish OB setup

      if(bullDisplace)
      {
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

void RegisterOrderBlocks(double atr)
{
   RegisterOrderBlocksShift(atr, 1);
}

//+------------------------------------------------------------------+
//| ReadHTFBias — EMA20 slope + price position helper               |
//| Returns +1=bullish, -1=bearish, 0=flat/ambiguous               |
//+------------------------------------------------------------------+
int ReadHTFBias(int handle, ENUM_TIMEFRAMES tf)
{
   if(handle == INVALID_HANDLE) return 0;
   double emaBuf[4];
   ArraySetAsSeries(emaBuf, true);
   if(CopyBuffer(handle, 0, 1, 4, emaBuf) < 4) return 0;
   double closeH = iClose(_Symbol, tf, 1);
   if(closeH <= 0) return 0;
   bool priceAbove = (closeH > emaBuf[0]);   // price above EMA
   bool emaRising  = (emaBuf[0] > emaBuf[3]); // EMA sloping up over 4 bars
   bool emaFalling = (emaBuf[0] < emaBuf[3]); // EMA sloping down
   if(priceAbove && emaRising)  return  1; // Bullish structure
   if(!priceAbove && emaFalling) return -1; // Bearish structure
   return 0; // Flat/ambiguous
}

//+------------------------------------------------------------------+
//| HTFBias — EMA20 slope + price position (robust structural bias)  |
//+------------------------------------------------------------------+
int HTFBias()
{
   if(g_tradingMode == MODE_SCALP)
   {
      // SCALP: H1 EMA20 bias only
      return ReadHTFBias(g_htfEmaScalp, PERIOD_H1);
   }
   else if(g_tradingMode == MODE_INTRADAY)
   {
      // INTRADAY: H4 EMA20 primary + H1 EMA20 secondary must agree
      int h4Bias = ReadHTFBias(g_htfEmaIntra1, PERIOD_H4);
      int h1Bias = ReadHTFBias(g_htfEmaIntra2, PERIOD_H1);
      if(h4Bias == 0) return h1Bias; // H4 flat: defer to H1
      if(h1Bias == 0) return h4Bias; // H1 flat: use H4
      if(h4Bias == h1Bias) return h4Bias; // Both agree: strong signal
      return 0; // Conflicting: neutral
   }
   else // MODE_SWING
   {
      // SWING: W1 EMA20 primary + D1 EMA20 secondary
      int w1Bias = ReadHTFBias(g_htfEmaSwing1, PERIOD_W1);
      int d1Bias = ReadHTFBias(g_htfEmaSwing2, PERIOD_D1);
      if(w1Bias == 0) return d1Bias; // W1 flat: defer to D1
      if(d1Bias == 0) return w1Bias; // D1 flat: use W1
      if(w1Bias == d1Bias) return w1Bias; // Both agree: strong signal
      return 0; // Conflicting: neutral
   }
}

//+------------------------------------------------------------------+
//| TFLabel                                                          |
//+------------------------------------------------------------------+
string TFLabel(ENUM_TIMEFRAMES tf)
{
   switch(tf)
   {
      case PERIOD_M1:  return "M1";
      case PERIOD_M5:  return "M5";
      case PERIOD_M15: return "M15";
      case PERIOD_M30: return "M30";
      case PERIOD_H1:  return "H1";
      case PERIOD_H4:  return "H4";
      case PERIOD_D1:  return "D1";
      case PERIOD_W1:  return "W1";
      case PERIOD_MN1: return "MN";
      default:         return StringFormat("TF%d", PeriodSeconds(tf)/60);
   }
}

//+------------------------------------------------------------------+
//| DrawBiasBackground                                               |
//+------------------------------------------------------------------+
void DrawBiasBackground(int bias)
{
   string name = OBJ_BG;
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, 0, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_FILL,   true);
      ObjectSetInteger(0, name, OBJPROP_BACK,   true);
      ObjectSetInteger(0, name, OBJPROP_WIDTH,  1);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   
   datetime t1 = iTime(_Symbol, Period(), 200);
   datetime t2 = iTime(_Symbol, Period(), 0) + PeriodSeconds(Period()) * 200;
   double   hi = iHigh(_Symbol, Period(), iHighest(_Symbol, Period(), MODE_HIGH, 200, 0)) * 2.0;
   double   lo = iLow(_Symbol,  Period(), iLowest(_Symbol,  Period(), MODE_LOW,  200, 0)) * 0.5;
   
   ObjectSetInteger(0, name, OBJPROP_TIME,  0, t1);
   ObjectSetDouble(0,  name, OBJPROP_PRICE, 0, hi);
   ObjectSetInteger(0, name, OBJPROP_TIME,  1, t2);
   ObjectSetDouble(0,  name, OBJPROP_PRICE, 1, lo);
   
   color bgClr = bias > 0 ? C'10,24,15' : (bias < 0 ? C'24,12,12' : C'15,15,18');
   ObjectSetInteger(0, name, OBJPROP_COLOR, bgClr);
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| CalcStrength — Multi-factor signal quality scorer                |
//+------------------------------------------------------------------+
int CalcStrength(bool isBuy, bool hasFVGorMSS)
{
   int score = 0;

   // Factor 1: HTF bias alignment with signal direction
   int bias = HTFBias();
   if((isBuy && bias > 0) || (!isBuy && bias < 0))
      score++;

   // Factor 2: Has FVG / MSS confluence
   if(hasFVGorMSS)
      score++;

   // Factor 3: RSI confluence (oversold for buy, overbought for sell)
   double rsiBuf[1];
   if(CopyBuffer(g_rsiHandle, 0, 1, 1, rsiBuf) == 1)
   {
      if(isBuy  && rsiBuf[0] < 45.0) score++; // RSI below 45 = oversold momentum helps buys
      if(!isBuy && rsiBuf[0] > 55.0) score++; // RSI above 55 = overbought momentum helps sells
   }

   // Clamp to 1-3 range
   if(score >= 3) return 3;
   if(score == 2) return 2;
   return 1;
}

//+------------------------------------------------------------------+
//| DrawSRLine                                                       |
//+------------------------------------------------------------------+
void DrawSRLine(string name, double price, color clr, string desc)
{
   ObjectDelete(0, name);
   ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DOT);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   ObjectSetString(0, name, OBJPROP_TEXT, desc);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
}

//+------------------------------------------------------------------+
//| DrawPersistantLevels                                             |
//+------------------------------------------------------------------+
void DrawPersistantLevels(ulong sigID, double entry, double sl, double tp1, double tp2, double tp3, bool isBuy)
{
   string idStr = IntegerToString(sigID);
   DrawSRLine("BG_LEVEL_ENTRY_" + idStr, entry, C'0,229,255', "ENTRY ["+idStr+"]");
   DrawSRLine("BG_LEVEL_SL_" + idStr,    sl,    C'255,45,85', "SL");
   DrawSRLine("BG_LEVEL_TP1_" + idStr,   tp1,   C'0,230,118', "TP1 1:1");
   DrawSRLine("BG_LEVEL_TP2_" + idStr,   tp2,   C'0,230,118', "TP2 1:2");
   DrawSRLine("BG_LEVEL_TP3_" + idStr,   tp3,   C'0,230,118', "TP3 1:3");
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| UpdateSupportResistance                                          |
//+------------------------------------------------------------------+
void UpdateSupportResistance()
{
   ObjectsDeleteAll(0, "BG_SR_");
   
   int lookback = 300;
   int maxSwings = 100;
   double swingPrices[];
   bool swingIsHigh[];
   ArrayResize(swingPrices, maxSwings);
   ArrayResize(swingIsHigh, maxSwings);
   int swingCount = 0;
   
   double atr = iATRVal();
   if(atr <= 0) return;
   
   // Scan for swing highs and lows
   for(int i = 5; i < lookback - 5; i++)
   {
      double h = iHigh(_Symbol, Period(), i);
      double l = iLow(_Symbol, Period(), i);
      
      bool isHigh = true;
      for(int j = 1; j <= 5; j++)
      {
         if(iHigh(_Symbol, Period(), i-j) >= h || iHigh(_Symbol, Period(), i+j) > h)
         {
            isHigh = false;
            break;
         }
      }
      if(isHigh && swingCount < maxSwings)
      {
         swingPrices[swingCount] = h;
         swingIsHigh[swingCount] = true;
         swingCount++;
      }
      
      bool isLow = true;
      for(int j = 1; j <= 5; j++)
      {
         if(iLow(_Symbol, Period(), i-j) <= l || iLow(_Symbol, Period(), i+j) < l)
         {
            isLow = false;
            break;
         }
      }
      if(isLow && swingCount < maxSwings)
      {
         swingPrices[swingCount] = l;
         swingIsHigh[swingCount] = false;
         swingCount++;
      }
   }
   
   // Cluster swing points (distance tolerance = 0.25 * ATR)
   double clusterTol = 0.25 * atr;
   
   struct SRCluster
   {
      double price;
      int    touches;
      bool   isResistance;
   };
   
   SRCluster clusters[100];
   int clusterCount = 0;
   
   for(int i = 0; i < swingCount; i++)
   {
      double p = swingPrices[i];
      bool isH = swingIsHigh[i];
      
      bool found = false;
      for(int c = 0; c < clusterCount; c++)
      {
         if(clusters[c].isResistance == isH && MathAbs(clusters[c].price - p) <= clusterTol)
         {
            clusters[c].price = (clusters[c].price * clusters[c].touches + p) / (clusters[c].touches + 1);
            clusters[c].touches++;
            found = true;
            break;
         }
      }
      
      if(!found && clusterCount < 100)
      {
         clusters[clusterCount].price = p;
         clusters[clusterCount].touches = 1;
         clusters[clusterCount].isResistance = isH;
         clusterCount++;
      }
   }
   
   double currentPrice = iClose(_Symbol, Period(), 0);
   
   SRCluster resist[];
   SRCluster support[];
   ArrayResize(resist, 0);
   ArrayResize(support, 0);
   
   for(int c = 0; c < clusterCount; c++)
   {
      if(clusters[c].isResistance && clusters[c].price > currentPrice)
      {
         int sz = ArraySize(resist);
         ArrayResize(resist, sz + 1);
         resist[sz] = clusters[c];
      }
      else if(!clusters[c].isResistance && clusters[c].price < currentPrice)
      {
         int sz = ArraySize(support);
         ArrayResize(support, sz + 1);
         support[sz] = clusters[c];
      }
   }
   
   // Sort resist ascending (closest first)
   int rSize = ArraySize(resist);
   for(int i = 0; i < rSize - 1; i++)
   {
      for(int j = i + 1; j < rSize; j++)
      {
         if(resist[i].price > resist[j].price)
         {
            SRCluster tmp = resist[i];
            resist[i] = resist[j];
            resist[j] = tmp;
         }
      }
   }
   
   // Sort support descending (closest first)
   int sSize = ArraySize(support);
   for(int i = 0; i < sSize - 1; i++)
   {
      for(int j = i + 1; j < sSize; j++)
      {
         if(support[i].price < support[j].price)
         {
            SRCluster tmp = support[i];
            support[i] = support[j];
            support[j] = tmp;
         }
      }
   }
   
   // Draw top 3 Resistances
   int drawRes = MathMin(rSize, 3);
   for(int i = 0; i < drawRes; i++)
   {
      string name = "BG_SR_RES_" + IntegerToString(i + 1);
      double price = resist[i].price;
      string desc = StringFormat("RESISTANCE %d [%.2f]", i + 1, price);
      if(resist[i].touches >= 2) desc += " (VERIFIED)";
      DrawSRLine(name, price, C'255,45,85', desc);
   }
   
   // Draw top 3 Supports
   int drawSup = MathMin(sSize, 3);
   for(int i = 0; i < drawSup; i++)
   {
      string name = "BG_SR_SUP_" + IntegerToString(i + 1);
      double price = support[i].price;
      string desc = StringFormat("SUPPORT ZONE %d [%.2f]", i + 1, price);
      if(support[i].touches >= 2) desc += " (VERIFIED)";
      DrawSRLine(name, price, C'0,230,118', desc);
   }
}

//+------------------------------------------------------------------+
//| CheckSignalInvalidation                                          |
//+------------------------------------------------------------------+
void CheckSignalInvalidation()
{
   int total = ObjectsTotal(0, 0, -1);
   
   for(int i = total - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i);
      if(StringFind(name, "BG_LEVEL_ENTRY_") == 0)
      {
         string idStr = StringSubstr(name, 15);
         ulong sigID = StringToInteger(idStr);
         
         double entryPrice = ObjectGetDouble(0, "BG_LEVEL_ENTRY_" + idStr, OBJPROP_PRICE);
         double slPrice    = ObjectGetDouble(0, "BG_LEVEL_SL_" + idStr,    OBJPROP_PRICE);
         double tp3Price   = ObjectGetDouble(0, "BG_LEVEL_TP3_" + idStr,   OBJPROP_PRICE);
         
         if(slPrice <= 0 || entryPrice <= 0) continue;
         
         bool isBuy = (slPrice < entryPrice);
         bool invalidate = false;
         bool completed = false;
         
         double low1 = iLow(_Symbol, Period(), 1);
         double high1 = iHigh(_Symbol, Period(), 1);
         
         if(isBuy)
         {
            if(low1 <= slPrice) invalidate = true;
            else if(high1 >= tp3Price) completed = true;
         }
         else
         {
            if(high1 >= slPrice) invalidate = true;
            else if(low1 <= tp3Price) completed = true;
         }
         
         if(invalidate || completed)
         {
            // Delete levels
            ObjectDelete(0, "BG_LEVEL_ENTRY_" + idStr);
            ObjectDelete(0, "BG_LEVEL_SL_" + idStr);
            ObjectDelete(0, "BG_LEVEL_TP1_" + idStr);
            ObjectDelete(0, "BG_LEVEL_TP2_" + idStr);
            ObjectDelete(0, "BG_LEVEL_TP3_" + idStr);
            
            // If matches current dashboard signal, clear it
            if(g_activeSignal.active && g_lastSignalID == sigID)
            {
               g_activeSignal.active = false;
               g_dash.UpdateSignal(false, false, 0, 0, 0, 0, 0, 0, "", false);
            }
            
            // Send Alert
            if(InpAlertsEnabled)
            {
               string status = invalidate ? "INVALIDATED (SL HIT)" : "COMPLETED (TP3 HIT)";
               string msg = StringFormat("BLUE GATE AI: Signal %d on %s has been %s", sigID, _Symbol, status);
               SendNotification(msg);
               Alert(msg);
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| CheckReentry                                                     |
//+------------------------------------------------------------------+
void CheckReentry()
{
   if(!g_activeSignal.active) return;
   
   bool isBuy = g_activeSignal.isBuy;
   double entry = g_activeSignal.entry;
   double sl = g_activeSignal.sl;
   
   datetime currentBarTime = iTime(_Symbol, Period(), 1);
   static datetime lastReentryTime = 0;
   if(currentBarTime == lastReentryTime) return;
   
   double low1  = iLow(_Symbol,  Period(), 1);
   double high1 = iHigh(_Symbol, Period(), 1);
   
   bool pullback = false;
   bool confirmed = false;
   
   if(isBuy)
   {
      // Pullback to entry zone
      if(low1 <= entry && low1 > sl) pullback = true;
      if(pullback && g_candle.IsBullishConfirmation(1)) confirmed = true;
   }
   else
   {
      // Pullback to entry zone
      if(high1 >= entry && high1 < sl) pullback = true;
      if(pullback && g_candle.IsBearishConfirmation(1)) confirmed = true;
   }
   
   if(confirmed)
   {
      lastReentryTime = currentBarTime;
      ulong reentryID = (ulong)TimeCurrent();
      
      // Print re-entry arrow
      string arwName = "BG_ARW_RE_" + IntegerToString((int)reentryID);
      double slDist = MathAbs(entry - sl);
      double arwPrice = isBuy ? low1 - slDist * 0.3 : high1 + slDist * 0.3;
      
      ObjectCreate(0, arwName, OBJ_ARROW, 0, currentBarTime, arwPrice);
      ObjectSetInteger(0, arwName, OBJPROP_ARROWCODE, isBuy ? 233 : 234);
      ObjectSetInteger(0, arwName, OBJPROP_COLOR,     isBuy ? C'0,229,255' : C'255,214,0'); // Cyan/Yellow re-entry markers
      ObjectSetInteger(0, arwName, OBJPROP_WIDTH,     4);
      ObjectSetInteger(0, arwName, OBJPROP_SELECTABLE, false);
      
      // Set new targets scaled from the re-entry entry price (close of bar[1])
      double newEntry = iClose(_Symbol, Period(), 1);
      double newSlDist = MathAbs(newEntry - sl);
      double tp1 = isBuy ? newEntry + newSlDist : newEntry - newSlDist;
      double tp2 = isBuy ? newEntry + newSlDist * 2.0 : newEntry - newSlDist * 2.0;
      double tp3 = isBuy ? newEntry + newSlDist * InpTPMultiplier : newEntry - newSlDist * InpTPMultiplier;
      
      DrawPersistantLevels(reentryID, newEntry, sl, tp1, tp2, tp3, isBuy);
      
      // Update active state
      g_activeSignal.entry = newEntry;
      g_activeSignal.tp1 = tp1;
      g_activeSignal.tp2 = tp2;
      g_activeSignal.tp3 = tp3;
      g_activeSignal.strategy = g_activeSignal.strategy + " (RE-ENTRY)";
      
      g_dash.UpdateSignal(true, isBuy, newEntry, sl, tp1, tp2, tp3, g_activeSignal.strength, g_activeSignal.strategy, false, g_activeSignal.tf);
      
      if(InpAlertsEnabled)
      {
         string dir = isBuy ? "BUY RE-ENTRY" : "SELL RE-ENTRY";
         string msg = StringFormat("BLUE GATE AI: %s re-entry signal on %s at %.5f | SL: %.5f | TP1: %.5f", dir, _Symbol, newEntry, sl, tp1);
         SendNotification(msg);
         Alert(msg);
      }
   }
}

//+------------------------------------------------------------------+
//| UpdateCandleTimer                                                |
//+------------------------------------------------------------------+
void UpdateCandleTimer(string text)
{
   // Candle countdown line
   string name = "BG_CandleTimer";
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   }
   ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_RIGHT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  450);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  20);
   ObjectSetString(0,  name, OBJPROP_FONT,       "Segoe UI");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   11);
   ObjectSetInteger(0, name, OBJPROP_COLOR,      C'0,229,255');
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_BACK,       false);
   ObjectSetString(0,  name, OBJPROP_TEXT,       text);

   // Heartbeat line: live server time — proves system is running every second
   string hbName = "BG_Heartbeat";
   if(ObjectFind(0, hbName) < 0)
   {
      ObjectCreate(0, hbName, OBJ_LABEL, 0, 0, 0);
   }
   ObjectSetInteger(0, hbName, OBJPROP_CORNER,     CORNER_RIGHT_UPPER);
   ObjectSetInteger(0, hbName, OBJPROP_XDISTANCE,  450);
   ObjectSetInteger(0, hbName, OBJPROP_YDISTANCE,  36);
   ObjectSetString(0,  hbName, OBJPROP_FONT,       "Segoe UI");
   ObjectSetInteger(0, hbName, OBJPROP_FONTSIZE,   8);
   ObjectSetInteger(0, hbName, OBJPROP_COLOR,      C'0,160,80');
   ObjectSetInteger(0, hbName, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, hbName, OBJPROP_BACK,       false);

   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   string hbText = StringFormat("● LIVE  %02d:%02d:%02d", dt.hour, dt.min, dt.sec);
   ObjectSetString(0, hbName, OBJPROP_TEXT, hbText);

   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Helper to read single ATR value                                  |
//+------------------------------------------------------------------+
double iATRValShift(int shift)
{
   double atrBuf[1];
   if(CopyBuffer(g_atrHandle, 0, shift, 1, atrBuf) < 1) return 0;
   return atrBuf[0];
}

double iATRVal()
{
   return iATRValShift(1);
}

//+------------------------------------------------------------------+
//| OnChartEvent                                                     |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_OBJECT_CLICK)
   {
      if(g_dash.OnToggleClick(sparam))
      {
         // INSTANT mode switch: update everything immediately, don't wait for a tick
         g_tradingMode = g_dash.GetMode();

         // Hard reset all state
         g_historyScanned      = false;
         g_activeSignal.active = false;
         g_setup.active        = false;
         g_lastBarTime         = 0;

         // Reinitialize all modules for the new mode
         g_swing.Init(_Symbol, Period());
         g_liq.Init(_Symbol, Period(), 10);
         g_fvg.Init(_Symbol, Period(), g_dash.IsFVGVisible());
         g_mss.Init(_Symbol, Period());
         g_bb.Init(_Symbol, Period(), g_dash.IsOBVisible());
         g_pd.Init(_Symbol, Period());

         // Clear chart drawings that are mode-specific
         ObjectsDeleteAll(0, "BG_LEVEL_");
         ObjectsDeleteAll(0, "BG_ARW_");
         ObjectsDeleteAll(0, "BG_SR_");
         ObjectsDeleteAll(0, "BG_HIST_");
         ObjectsDeleteAll(0, "BG_FVG_");
         ObjectsDeleteAll(0, "BG_BB_");

         // Show scanning state on dashboard immediately
         g_dash.UpdateSignal(false, false, 0, 0, 0, 0, 0, 0, "", false);

         ChartRedraw(0);
         // OnTimer will pick up g_historyScanned=false and run ScanHistory immediately
      }
   }
}

//+------------------------------------------------------------------+
//| DrawLogo                                                         |
//+------------------------------------------------------------------+
void DrawLogo()
{
   string logoRes = "\\Images\\BLUEGATE\\logo.png";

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
