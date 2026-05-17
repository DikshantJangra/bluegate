//+------------------------------------------------------------------+
//| TestLiquiditySweep.mq5                                           |
//+------------------------------------------------------------------+
#include "MockLiquiditySweep.mqh"

void TestScanLevels_FindsEqualHighs()
{
   CMockLiquiditySweep ls;
   ls.Init("EURUSD", PERIOD_H1, 10);
   ls.SetMockPipSize(0.0001); // 1 pip

   // Clear defaults - use distinct values so they don't match as equal highs/lows
   for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

   // Set equal highs at bars 5 and 10
   ls.SetMockData(5, 1.1000, 1.0900, 1.0950);
   ls.SetMockData(10, 1.1005, 1.0900, 1.0950); // within 10 pips (0.0010)

   ls.ScanLevels(20);

   bool foundBuySide = false;
   for(int i = 0; i < ls.Count(); i++)
   {
      EqualLevel lvl = ls.GetLevel(i);
      if(lvl.isBuySide && MathAbs(lvl.price - 1.10025) < 0.00001)
      {
         foundBuySide = true;
         break;
      }
   }

   if(foundBuySide)
      Print("TestScanLevels_FindsEqualHighs: PASSED");
   else
      Print("TestScanLevels_FindsEqualHighs: FAILED");
}

void TestScanLevels_ToleranceLogic()
{
   CMockLiquiditySweep ls;
   ls.Init("EURUSD", PERIOD_H1, 10); // 10 pips tolerance
   ls.SetMockPipSize(0.0001); // 1 pip

   // Clear defaults
   for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

   // Set highs outside tolerance (15 pips apart)
   ls.SetMockData(5, 1.1000, 1.0900, 1.0950);
   ls.SetMockData(10, 1.1015, 1.0800, 1.0950);

   ls.ScanLevels(20);

   if(ls.Count() == 0)
   {
      // Also check lows that ARE in tolerance
      ls.SetMockData(15, 1.1000, 1.0800, 1.0850);
      ls.SetMockData(20, 1.1015, 1.0805, 1.0850);
      ls.ScanLevels(30);

      if(ls.Count() == 1 && !ls.GetLevel(0).isBuySide)
         Print("TestScanLevels_ToleranceLogic: PASSED");
      else
         Print("TestScanLevels_ToleranceLogic: FAILED (found wrong side or count: ", ls.Count(), ")");
   }
   else
   {
      Print("TestScanLevels_ToleranceLogic: FAILED (found levels outside tolerance)");
   }
}

void TestScanLevels_ArrayShifting()
{
   CMockLiquiditySweep ls;
   ls.Init("EURUSD", PERIOD_H1, 10);
   ls.SetMockPipSize(0.0001); // 1 pip

   // Clear defaults
   for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

   // Create more than MAX_EQ_LEVELS (10) pairs of equal highs
   for(int i = 2; i < 30; i += 2)
   {
       // i and i+1 are equal
       double price = 1.1000 + i * 0.0010; // distinct prices
       ls.SetMockData(i, price, 1.0 - i*0.01, 1.0);
       ls.SetMockData(i+1, price, 1.0 - (i+1)*0.01, 1.0);
   }

   ls.ScanLevels(40);

   if(ls.Count() == 10) // MAX_EQ_LEVELS
      Print("TestScanLevels_ArrayShifting: PASSED");
   else
      Print("TestScanLevels_ArrayShifting: FAILED (count=", ls.Count(), ")");
}

void TestBuySideSweep()
{
   CMockLiquiditySweep ls;
   ls.Init("EURUSD", PERIOD_H1, 10);
   ls.SetMockPipSize(0.0001); // 1 pip

   // Clear defaults
   for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

   // Establish a buy-side level
   ls.SetMockData(5, 1.1000, 1.0900, 1.0950);
   ls.SetMockData(10, 1.1000, 1.0900, 1.0950);
   ls.ScanLevels(20);

   // Current bar (1) pierces the level (1.1000 + tol) but closes below
   ls.SetMockData(1, 1.1020, 1.0900, 1.0990); // high > 1.1010, close < 1.1000

   double sweptLvl = 0;
   bool swept = ls.BuySideSweep(sweptLvl);

   if(swept && MathAbs(sweptLvl - 1.1000) < 0.00001)
      Print("TestBuySideSweep: PASSED");
   else
      Print("TestBuySideSweep: FAILED");
}

void OnStart()
{
   Print("Running LiquiditySweep Tests...");
   TestScanLevels_FindsEqualHighs();
   TestScanLevels_ToleranceLogic();
   TestScanLevels_ArrayShifting();
   TestBuySideSweep();
}
