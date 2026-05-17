//+------------------------------------------------------------------+
//|                                           TestLiquiditySweep.mq5 |
//|                                     Testing LiquiditySweep class |
//+------------------------------------------------------------------+
#property copyright "Testing Script"
#property link      ""
#property version   "1.00"

// Mock variables
double g_mock_low   = 0.0;
double g_mock_close = 0.0;
double g_mock_high  = 0.0;
double g_mock_point = 0.0001;
int    g_mock_digits = 4;
int    g_mock_bars  = 1000;

// Intercept MT5 built-in functions via macros
#define iLow(sym, tf, shift) g_mock_low
#define iClose(sym, tf, shift) g_mock_close
#define iHigh(sym, tf, shift) g_mock_high
#define iTime(sym, tf, shift) 0

#define SymbolInfoDouble(sym, prop_id) g_mock_point
#define SymbolInfoInteger(sym, prop_id) g_mock_digits
#define SeriesInfoInteger(sym, tf, prop_id) g_mock_bars
#define MathAbs(val) ((val) < 0 ? -(val) : (val))

// Include the class to be tested
#include "../core/LiquiditySweep.mqh"

// Simple assertion macro
#define ASSERT_TRUE(condition, msg) if(!(condition)) { Print("FAIL: ", msg); return false; } else { Print("PASS: ", msg); }
#define ASSERT_FALSE(condition, msg) if(condition) { Print("FAIL: ", msg); return false; } else { Print("PASS: ", msg); }

// Test cases
bool TestSellSideSweep_ValidSweep()
{
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", 0, 10);

   // Inject a Sell-Side liquidity level manually for testing
   // Using a public method if possible, but we don't have public add.
   // Instead, we can mock iLow to scan and add it.
   // Let's use a trick: the scanner uses iHigh and iLow.
   // Wait, CLiquiditySweep.ScanLevels scans history using iHigh, iLow.
   // Since iHigh/iLow return constant mock values, scanning will find equal highs/lows easily.

   g_mock_low = 1.1000;
   g_mock_high = 1.1100;
   sweep.ScanLevels(10); // Will add 1.1000 as sell-side and 1.1100 as buy-side

   // Valid Sweep Scenario
   // Level is 1.1000. Tolerance is 10 pips = 0.0010.
   // Low goes below lvl - tol (e.g. 1.0980)
   // Close reclaims level (e.g. 1.1010)
   g_mock_low = 1.0980;
   g_mock_close = 1.1010;

   double sweptLevel = 0.0;
   bool result = sweep.SellSideSweep(sweptLevel);

   ASSERT_TRUE(result, "TestSellSideSweep_ValidSweep - Should detect sweep");
   ASSERT_TRUE(sweptLevel == 1.1000, "TestSellSideSweep_ValidSweep - Swept level should be 1.1000");

   return true;
}

bool TestSellSideSweep_InsufficientPierce()
{
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", 0, 10);

   g_mock_low = 1.1000;
   g_mock_high = 1.1100;
   sweep.ScanLevels(10);

   // Insufficient Pierce Scenario
   // Level is 1.1000. Tolerance is 0.0010.
   // Low is 1.0995 (not below 1.1000 - 0.0010 = 1.0990)
   // Close is 1.1010
   g_mock_low = 1.0995;
   g_mock_close = 1.1010;

   double sweptLevel = 0.0;
   bool result = sweep.SellSideSweep(sweptLevel);

   ASSERT_FALSE(result, "TestSellSideSweep_InsufficientPierce - Should not detect sweep");

   return true;
}

bool TestSellSideSweep_FailedReclaim()
{
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", 0, 10);

   g_mock_low = 1.1000;
   g_mock_high = 1.1100;
   sweep.ScanLevels(10);

   // Failed Reclaim Scenario
   // Level is 1.1000. Tolerance is 0.0010.
   // Low is 1.0980 (pierces enough)
   // Close is 1.0990 (does not close above 1.1000)
   g_mock_low = 1.0980;
   g_mock_close = 1.0990;

   double sweptLevel = 0.0;
   bool result = sweep.SellSideSweep(sweptLevel);

   ASSERT_FALSE(result, "TestSellSideSweep_FailedReclaim - Should not detect sweep");

   return true;
}

bool TestSellSideSweep_WrongSide()
{
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", 0, 10);

   // Let's test against a buy-side level.
   // If we only look at buy-side sweeps, SellSideSweep shouldn't trigger.
   // Scan will add both buy-side (1.1100) and sell-side (1.1000).
   g_mock_low = 1.1000;
   g_mock_high = 1.1100;
   sweep.ScanLevels(10);

   // Try to trigger a sweep on the buy-side level using SellSideSweep
   // Level is 1.1100.
   // Low is 1.1080 (below 1.1100 - 0.0010)
   // Close is 1.1110 (above 1.1100)
   g_mock_low = 1.1080;
   g_mock_close = 1.1110;

   double sweptLevel = 0.0;
   bool result = sweep.SellSideSweep(sweptLevel);

   // It should be false because the level 1.1100 is buy-side.
   // Note: The sell-side level is 1.1000, so 1.1080 low and 1.1110 close won't sweep 1.1000 either.
   ASSERT_FALSE(result, "TestSellSideSweep_WrongSide - Should not detect sell-side sweep on a buy-side level");

   return true;
}

bool TestSellSideSweep_AlreadySwept()
{
   CLiquiditySweep sweep;
   sweep.Init("EURUSD", 0, 10);

   g_mock_low = 1.1000;
   g_mock_high = 1.1100;
   sweep.ScanLevels(10);

   // First sweep - valid
   g_mock_low = 1.0980;
   g_mock_close = 1.1010;
   double sweptLevel = 0.0;
   bool result1 = sweep.SellSideSweep(sweptLevel);
   ASSERT_TRUE(result1, "TestSellSideSweep_AlreadySwept - Setup - First sweep should be valid");

   // Second sweep on the same level should fail because it's marked as swept
   bool result2 = sweep.SellSideSweep(sweptLevel);
   ASSERT_FALSE(result2, "TestSellSideSweep_AlreadySwept - Should not sweep an already swept level");

   return true;
}

void OnStart()
{
   Print("Running LiquiditySweep Tests...");

   int passed = 0;
   int total = 5;

   if(TestSellSideSweep_ValidSweep()) passed++;
   if(TestSellSideSweep_InsufficientPierce()) passed++;
   if(TestSellSideSweep_FailedReclaim()) passed++;
   if(TestSellSideSweep_WrongSide()) passed++;
   if(TestSellSideSweep_AlreadySwept()) passed++;

   Print("Tests Passed: ", passed, "/", total);
}
