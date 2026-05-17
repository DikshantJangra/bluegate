//+------------------------------------------------------------------+
//|                                                     test_FVG.mq5 |
//+------------------------------------------------------------------+
#include "../core/FVG.mqh"

int tests_passed = 0;
int tests_failed = 0;

void AssertEqualString(string expected, string actual, string msg) {
   if (expected == actual) {
      tests_passed++;
   } else {
      tests_failed++;
      Print("FAIL: ", msg, " - Expected: ", expected, " Got: ", actual);
   }
}

void AssertEqualInt(int expected, int actual, string msg) {
   if (expected == actual) {
      tests_passed++;
   } else {
      tests_failed++;
      Print("FAIL: ", msg, " - Expected: ", IntegerToString(expected), " Got: ", IntegerToString(actual));
   }
}

void AssertEqualBool(bool expected, bool actual, string msg) {
   if (expected == actual) {
      tests_passed++;
   } else {
      tests_failed++;
      string expStr = expected ? "true" : "false";
      string actStr = actual ? "true" : "false";
      Print("FAIL: ", msg, " - Expected: ", expStr, " Got: ", actStr);
   }
}

void Test_FVG_Init_Normal() {
   CFVG fvg;
   fvg.Init("EURUSD", PERIOD_H1, true);

   AssertEqualString("EURUSD", fvg.Symbol(), "Init normal - Symbol");
   AssertEqualInt(PERIOD_H1, fvg.Timeframe(), "Init normal - Timeframe");
   AssertEqualBool(true, fvg.IsDrawObjects(), "Init normal - DrawObjects");
   AssertEqualInt(0, fvg.Count(), "Init normal - Count");
}

void Test_FVG_Init_Empty() {
   CFVG fvg;
   fvg.Init("", PERIOD_M1, false);

   AssertEqualString("", fvg.Symbol(), "Init empty - Symbol");
   AssertEqualInt(PERIOD_M1, fvg.Timeframe(), "Init empty - Timeframe");
   AssertEqualBool(false, fvg.IsDrawObjects(), "Init empty - DrawObjects");
   AssertEqualInt(0, fvg.Count(), "Init empty - Count");
}

void Test_FVG_Init_Reinit() {
   CFVG fvg;
   fvg.Init("EURUSD", PERIOD_H1, true);
   // Some dummy update would go here to increment count
   fvg.Init("GBPUSD", PERIOD_M15, false);

   AssertEqualString("GBPUSD", fvg.Symbol(), "Init reinit - Symbol");
   AssertEqualInt(PERIOD_M15, fvg.Timeframe(), "Init reinit - Timeframe");
   AssertEqualBool(false, fvg.IsDrawObjects(), "Init reinit - DrawObjects");
   AssertEqualInt(0, fvg.Count(), "Init reinit - Count");
}

void OnStart()
{
   Print("Running FVG tests...");

   Test_FVG_Init_Normal();
   Test_FVG_Init_Empty();
   Test_FVG_Init_Reinit();

   Print("Tests passed: ", IntegerToString(tests_passed));
   Print("Tests failed: ", IntegerToString(tests_failed));
}
