//+------------------------------------------------------------------+
//|                                           LiquiditySweepTest.mq5 |
//+------------------------------------------------------------------+
#property copyright "Copyright 2024"
#property link      ""
#property version   "1.00"

// Mock state
double g_highs[];
double g_lows[];
double g_closes[];
datetime g_times[];
int g_bars = 0;

double g_current_high = 0.0;
double g_current_low = 0.0;
double g_current_close = 0.0;

double g_mock_point = 0.00001;
int g_mock_digits = 5;

double Mock_iHigh(string symbol, ENUM_TIMEFRAMES tf, int shift) {
   if (shift == 1) return g_current_high;
   if (shift >= 2 && shift < g_bars + 2) return g_highs[shift - 2];
   return 0.0;
}
double Mock_iLow(string symbol, ENUM_TIMEFRAMES tf, int shift) {
   if (shift == 1) return g_current_low;
   if (shift >= 2 && shift < g_bars + 2) return g_lows[shift - 2];
   return 0.0;
}
double Mock_iClose(string symbol, ENUM_TIMEFRAMES tf, int shift) {
   if (shift == 1) return g_current_close;
   if (shift >= 2 && shift < g_bars + 2) return g_closes[shift - 2];
   return 0.0;
}
datetime Mock_iTime(string symbol, ENUM_TIMEFRAMES tf, int shift) {
   if (shift >= 2 && shift < g_bars + 2) return g_times[shift - 2];
   return 0;
}

long Mock_SymbolInfoInteger(string symbol, ENUM_SYMBOL_INFO_INTEGER prop_id) {
   if(prop_id == SYMBOL_DIGITS) return g_mock_digits;
   return 0;
}
double Mock_SymbolInfoDouble(string symbol, ENUM_SYMBOL_INFO_DOUBLE prop_id) {
   if(prop_id == SYMBOL_POINT) return g_mock_point;
   return 0.0;
}
long Mock_SeriesInfoInteger(string symbol, ENUM_TIMEFRAMES tf, ENUM_SERIES_INFO_INTEGER prop_id) {
   if(prop_id == SERIES_BARS_COUNT) return g_bars + 2;
   return 0;
}

#define iHigh Mock_iHigh
#define iClose Mock_iClose
#define iLow Mock_iLow
#define iTime Mock_iTime
#define SymbolInfoInteger Mock_SymbolInfoInteger
#define SymbolInfoDouble Mock_SymbolInfoDouble
#define SeriesInfoInteger Mock_SeriesInfoInteger

#include "../core/LiquiditySweep.mqh"

int g_tests_run = 0;
int g_tests_passed = 0;

void AssertEqual(bool condition, string test_name) {
   g_tests_run++;
   if (condition) {
      g_tests_passed++;
      Print("PASS: ", test_name);
   } else {
      Print("FAIL: ", test_name);
   }
}

void ResetMocks() {
   ArrayResize(g_highs, 0);
   ArrayResize(g_lows, 0);
   ArrayResize(g_closes, 0);
   ArrayResize(g_times, 0);
   g_bars = 0;
   g_current_high = 0;
   g_current_low = 0;
   g_current_close = 0;
}

void AddBar(double h, double l, double c, datetime t) {
   int size = ArraySize(g_highs);
   ArrayResize(g_highs, size + 1);
   ArrayResize(g_lows, size + 1);
   ArrayResize(g_closes, size + 1);
   ArrayResize(g_times, size + 1);

   g_highs[size] = h;
   g_lows[size] = l;
   g_closes[size] = c;
   g_times[size] = t;
   g_bars = size + 1;
}

void Test_BuySideSweep_Basic() {
   ResetMocks();
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", PERIOD_M15, 10); // 10 pips tolerance

   // Create an equal high at 1.10000
   AddBar(1.10000, 1.09000, 1.09500, 1000);
   AddBar(1.10000, 1.09000, 1.09500, 2000);

   sweep.Update(); // Scans and adds level 1.10000

   // Current bar sweeps the level: wick goes to 1.10200, close is below 1.10000 (e.g. 1.09900)
   g_current_high = 1.10200;
   g_current_close = 1.09900;

   double swept_level = 0.0;
   bool result = sweep.BuySideSweep(swept_level);

   AssertEqual(result == true, "BuySideSweep detects basic sweep");
   AssertEqual(swept_level == 1.10000, "BuySideSweep sets correct swept level");
}

void Test_BuySideSweep_NoSweep() {
   ResetMocks();
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", PERIOD_M15, 10);

   AddBar(1.10000, 1.09000, 1.09500, 1000);
   AddBar(1.10000, 1.09000, 1.09500, 2000);
   sweep.Update();

   // High is below the level, so no sweep
   g_current_high = 1.09900;
   g_current_close = 1.09800;

   double swept_level = 0.0;
   bool result = sweep.BuySideSweep(swept_level);

   AssertEqual(result == false, "BuySideSweep returns false when high is below level");
}

void Test_BuySideSweep_CloseAbove() {
   ResetMocks();
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", PERIOD_M15, 10);

   AddBar(1.10000, 1.09000, 1.09500, 1000);
   AddBar(1.10000, 1.09000, 1.09500, 2000);
   sweep.Update();

   // High above level, but close is also above level (breakout, not a sweep)
   g_current_high = 1.10300;
   g_current_close = 1.10100;

   double swept_level = 0.0;
   bool result = sweep.BuySideSweep(swept_level);

   AssertEqual(result == false, "BuySideSweep returns false when close is above level");
}

void Test_BuySideSweep_WithinTolerance() {
   ResetMocks();
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", PERIOD_M15, 10); // 10 pips tolerance -> 0.00100

   AddBar(1.10000, 1.09000, 1.09500, 1000);
   AddBar(1.10000, 1.09000, 1.09500, 2000);
   sweep.Update();

   // high needs to be > lvl + tol
   // lvl = 1.10000, tol = 0.00100
   // high > 1.10100

   // Test just below tolerance
   g_current_high = 1.10050; // Not high enough to sweep beyond tolerance
   g_current_close = 1.09900;

   double swept_level = 0.0;
   bool result = sweep.BuySideSweep(swept_level);

   AssertEqual(result == false, "BuySideSweep returns false when high doesn't exceed tolerance");

   // Test just above tolerance
   g_current_high = 1.10101;
   g_current_close = 1.09900;

   result = sweep.BuySideSweep(swept_level);
   AssertEqual(result == true, "BuySideSweep returns true when high barely exceeds tolerance");
}

void Test_SellSideSweep_Basic() {
   ResetMocks();
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", PERIOD_M15, 10); // 10 pips tolerance

   // Create an equal low at 1.09000
   AddBar(1.10000, 1.09000, 1.09500, 1000);
   AddBar(1.10000, 1.09000, 1.09500, 2000);

   sweep.Update(); // Scans and adds level 1.09000

   // Current bar sweeps the level: wick goes to 1.08800, close is above 1.09000 (e.g. 1.09100)
   g_current_low = 1.08800;
   g_current_close = 1.09100;

   double swept_level = 0.0;
   bool result = sweep.SellSideSweep(swept_level);

   AssertEqual(result == true, "SellSideSweep detects basic sweep");
   AssertEqual(swept_level == 1.09000, "SellSideSweep sets correct swept level");
}

void Test_SellSideSweep_NoSweep() {
   ResetMocks();
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", PERIOD_M15, 10);

   AddBar(1.10000, 1.09000, 1.09500, 1000);
   AddBar(1.10000, 1.09000, 1.09500, 2000);
   sweep.Update();

   // Low is above the level, so no sweep
   g_current_low = 1.09100;
   g_current_close = 1.09200;

   double swept_level = 0.0;
   bool result = sweep.SellSideSweep(swept_level);

   AssertEqual(result == false, "SellSideSweep returns false when low is above level");
}

void Test_SellSideSweep_CloseBelow() {
   ResetMocks();
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", PERIOD_M15, 10);

   AddBar(1.10000, 1.09000, 1.09500, 1000);
   AddBar(1.10000, 1.09000, 1.09500, 2000);
   sweep.Update();

   // Low below level, but close is also below level (breakout, not a sweep)
   g_current_low = 1.08700;
   g_current_close = 1.08900;

   double swept_level = 0.0;
   bool result = sweep.SellSideSweep(swept_level);

   AssertEqual(result == false, "SellSideSweep returns false when close is below level");
}

void Test_SellSideSweep_WithinTolerance() {
   ResetMocks();
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", PERIOD_M15, 10); // 10 pips tolerance -> 0.00100

   AddBar(1.10000, 1.09000, 1.09500, 1000);
   AddBar(1.10000, 1.09000, 1.09500, 2000);
   sweep.Update();

   // low needs to be < lvl - tol
   // lvl = 1.09000, tol = 0.00100
   // low < 1.08900

   // Test just above tolerance
   g_current_low = 1.08950; // Not low enough to sweep beyond tolerance
   g_current_close = 1.09100;

   double swept_level = 0.0;
   bool result = sweep.SellSideSweep(swept_level);

   AssertEqual(result == false, "SellSideSweep returns false when low doesn't exceed tolerance");

   // Test just below tolerance
   g_current_low = 1.08899;
   g_current_close = 1.09100;

   result = sweep.SellSideSweep(swept_level);
   AssertEqual(result == true, "SellSideSweep returns true when low barely exceeds tolerance");
}

int OnInit() {
   Print("Starting LiquiditySweep tests...");

   Test_BuySideSweep_Basic();
   Test_BuySideSweep_NoSweep();
   Test_BuySideSweep_CloseAbove();
   Test_BuySideSweep_WithinTolerance();

   Test_SellSideSweep_Basic();
   Test_SellSideSweep_NoSweep();
   Test_SellSideSweep_CloseBelow();
   Test_SellSideSweep_WithinTolerance();

   Print(StringFormat("Tests Complete: %d / %d passed.", g_tests_passed, g_tests_run));
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) {}
void OnTick() {}
