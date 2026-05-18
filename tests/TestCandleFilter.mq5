//+------------------------------------------------------------------+
//|                                             TestCandleFilter.mq5 |
//|                                                       BLUEGATE   |
//+------------------------------------------------------------------+
#property strict

// Mocks for MT5 Built-ins to test CandleFilter logic independently
double g_mock_open[10];
double g_mock_high[10];
double g_mock_low[10];
double g_mock_close[10];
int    g_mock_bars = 10;

void ResetMocks()
{
   for(int i=0; i<10; i++)
   {
      g_mock_open[i]  = 1.0;
      g_mock_high[i]  = 1.0;
      g_mock_low[i]   = 1.0;
      g_mock_close[i] = 1.0;
   }
   g_mock_bars = 10;
}

void SetCandle(int bar, double o, double h, double l, double c)
{
   g_mock_open[bar]  = o;
   g_mock_high[bar]  = h;
   g_mock_low[bar]   = l;
   g_mock_close[bar] = c;
}

// Override MT5 functions with macros
#define iOpen(sym, tf, bar)  g_mock_open[bar]
#define iHigh(sym, tf, bar)  g_mock_high[bar]
#define iLow(sym, tf, bar)   g_mock_low[bar]
#define iClose(sym, tf, bar) g_mock_close[bar]
#define iBars(sym, tf)       g_mock_bars
#define MathAbs              MathAbs
#define MathMax              MathMax
#define MathMin              MathMin

#include "../core/CandleFilter.mqh"

// --- TEST FRAMEWORK ---
int g_tests_passed = 0;
int g_tests_failed = 0;

void AssertEqual(CANDLE_PATTERN expected, CANDLE_PATTERN actual, string testName)
{
   if(expected == actual)
   {
      Print("[PASS] ", testName);
      g_tests_passed++;
   }
   else
   {
      Print("[FAIL] ", testName, " | Expected: ", EnumToString(expected), " | Got: ", EnumToString(actual));
      g_tests_failed++;
   }
}

void AssertTrue(bool condition, string testName)
{
   if(condition)
   {
      Print("[PASS] ", testName);
      g_tests_passed++;
   }
   else
   {
      Print("[FAIL] ", testName, " | Expected: true | Got: false");
      g_tests_failed++;
   }
}

// --- TEST CASES ---

void TestHammer()
{
   ResetMocks();
   // Hammer: lower wick > 2x body, small upper wick, bullish close preferred
   // Body: 1.05 - 1.02 = 0.03
   // Lower wick: 1.02 - 0.90 = 0.12 ( > 2 * 0.03 = 0.06 )
   // Upper wick: 1.06 - 1.05 = 0.01 ( < 0.5 * 0.03 = 0.015 )
   SetCandle(1, 1.02, 1.06, 0.90, 1.05);

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_HAMMER, filter.Detect(1), "TestHammer");
}

void TestShootingStar()
{
   ResetMocks();
   // Shooting Star: upper wick > 2x body, small lower wick
   // Body: 1.05 - 1.02 = 0.03
   // Upper wick: 1.15 - 1.05 = 0.10 ( > 2 * 0.03 = 0.06 )
   // Lower wick: 1.02 - 1.01 = 0.01 ( < 0.5 * 0.03 = 0.015 )
   SetCandle(1, 1.05, 1.15, 1.01, 1.02);

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_SHOOTING_STAR, filter.Detect(1), "TestShootingStar");
}

void TestBullEngulf()
{
   ResetMocks();
   // Bullish Engulfing: prev bearish, current bullish body engulfs prev body
   // Bar 2 (prev): Open 1.05, Close 1.03 (Bearish)
   SetCandle(2, 1.05, 1.06, 1.02, 1.03);
   // Bar 1 (curr): Open 1.02, Close 1.06 (Bullish, engulfs 1.05 - 1.03)
   SetCandle(1, 1.02, 1.08, 1.01, 1.06);

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_BULL_ENGULF, filter.Detect(1), "TestBullEngulf");
}

void TestBearEngulf()
{
   ResetMocks();
   // Bearish Engulfing: prev bullish, current bearish body engulfs prev body
   // Bar 2 (prev): Open 1.02, Close 1.05 (Bullish)
   SetCandle(2, 1.02, 1.06, 1.01, 1.05);
   // Bar 1 (curr): Open 1.06, Close 1.01 (Bearish, engulfs 1.02 - 1.05)
   SetCandle(1, 1.06, 1.08, 1.00, 1.01);

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_BEAR_ENGULF, filter.Detect(1), "TestBearEngulf");
}

void TestOBReclaimBull()
{
   ResetMocks();
   // Bullish OB Reclaim: current bull closes above previous bear high
   // Bar 2 (prev): Open 1.05, Close 1.02, High 1.06 (Bearish)
   SetCandle(2, 1.05, 1.06, 1.01, 1.02);
   // Bar 1 (curr): Open 1.03, Close 1.07 (Bullish, closes above 1.06)
   SetCandle(1, 1.03, 1.08, 1.02, 1.07);

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_OB_RECLAIM_BULL, filter.Detect(1), "TestOBReclaimBull");
}

void TestOBRejectionBear()
{
   ResetMocks();
   // Bearish OB Rejection: current bear closes below previous bull low
   // Bar 2 (prev): Open 1.02, Close 1.05, Low 1.01 (Bullish)
   SetCandle(2, 1.02, 1.06, 1.01, 1.05);
   // Bar 1 (curr): Open 1.04, Close 1.00 (Bearish, closes below 1.01)
   SetCandle(1, 1.04, 1.05, 0.99, 1.00);

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_OB_REJECTION_BEAR, filter.Detect(1), "TestOBRejectionBear");
}

void TestMorningStar()
{
   ResetMocks();
   // Morning Star: bar+2 bearish, bar+1 small body (indecision), bar bullish
   // Bar 3 (prev prev): Open 1.10, Close 1.05 (Bearish, Body 0.05)
   SetCandle(3, 1.10, 1.11, 1.04, 1.05);
   // Bar 2 (prev): Open 1.02, Close 1.03 (Bullish, small body < 0.05 * 0.3 = 0.015) - Body 0.01
   SetCandle(2, 1.02, 1.05, 1.01, 1.03);
   // Bar 1 (curr): Open 1.04, Close 1.09 (Bullish, closes above midpoint of Bar 3: (1.10+1.05)/2 = 1.075)
   SetCandle(1, 1.04, 1.10, 1.03, 1.09);

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_MORNING_STAR, filter.Detect(1), "TestMorningStar");
}

void TestEveningStar()
{
   ResetMocks();
   // Evening Star: bar+2 bullish, bar+1 small body, bar bearish
   // Bar 3 (prev prev): Open 1.00, Close 1.05 (Bullish, Body 0.05)
   SetCandle(3, 1.00, 1.06, 0.99, 1.05);
   // Bar 2 (prev): Open 1.08, Close 1.07 (Bearish, small body < 0.015) - Body 0.01
   SetCandle(2, 1.08, 1.09, 1.06, 1.07);
   // Bar 1 (curr): Open 1.06, Close 1.01 (Bearish, closes below midpoint of Bar 3: (1.00+1.05)/2 = 1.025)
   SetCandle(1, 1.06, 1.07, 1.00, 1.01);

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_EVENING_STAR, filter.Detect(1), "TestEveningStar");
}

void TestConfirmations()
{
   ResetMocks();
   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);

   // Test Bullish Confirmation (Hammer)
   SetCandle(1, 1.02, 1.06, 0.90, 1.05);
   AssertTrue(filter.IsBullishConfirmation(1), "TestConfirmations_BullishHammer");

   ResetMocks();
   // Test Bearish Confirmation (Shooting Star)
   SetCandle(1, 1.05, 1.15, 1.01, 1.02);
   AssertTrue(filter.IsBearishConfirmation(1), "TestConfirmations_BearishShootingStar");
}

void TestNone()
{
   ResetMocks();
   // No clear pattern
   SetCandle(3, 1.05, 1.06, 1.04, 1.045);
   SetCandle(2, 1.04, 1.06, 1.03, 1.05); // Bull
   SetCandle(1, 1.05, 1.07, 1.04, 1.06); // Bull

   CCandleFilter filter;
   filter.Init("EURUSD", PERIOD_H1);
   AssertEqual(CP_NONE, filter.Detect(1), "TestNone");
}

// --- RUN TESTS ---
void OnStart()
{
   Print("--- RUNNING CANDLE FILTER TESTS ---");
   TestHammer();
   TestShootingStar();
   TestBullEngulf();
   TestBearEngulf();
   TestOBReclaimBull();
   TestOBRejectionBear();
   TestMorningStar();
   TestEveningStar();
   TestNone();
   TestConfirmations();

   Print("--- TEST SUMMARY ---");
   Print("PASSED: ", g_tests_passed);
   Print("FAILED: ", g_tests_failed);

   if(g_tests_failed > 0) {
      Print("TESTS FAILED!");
   } else {
      Print("ALL TESTS PASSED SUCCESSFULLY!");
   }
}
