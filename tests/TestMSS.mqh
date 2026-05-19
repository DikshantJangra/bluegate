//+------------------------------------------------------------------+
//| TestMSS.mqh — Tests for the Market Structure Shift module        |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_TEST_MSS_MQH
#define BLUEGATE_TEST_MSS_MQH
#include "../core/MSS.mqh"

class CTestMSS
{
public:
   static bool RunAllTests()
   {
      bool allPassed = true;

      Print("Running Tests for MSS...");

      allPassed &= TestArmBullishMSS_WithValidSwingHigh();
      allPassed &= TestArmBullishMSS_WithZeroSwingHigh();

      if(allPassed)
         Print("All MSS tests PASSED!");
      else
         Print("Some MSS tests FAILED.");

      return allPassed;
   }

private:
   static bool TestArmBullishMSS_WithValidSwingHigh()
   {
      CMSS mss;
      mss.Init("EURUSD", PERIOD_M15);

      double sweepLow = 1.1000;
      datetime sweepTime = D'2023.10.01 12:00';
      mss.ArmBullishMSS(sweepLow, sweepTime, 1.1050);

      bool passed = true;
      if(!mss.IsBullMSSPending())      { Print("FAIL: Expected BullMSSPending to be true"); passed = false; }
      if(mss.IsBullMSSConfirmed())     { Print("FAIL: Expected BullMSSConfirmed to be false"); passed = false; }
      if(mss.GetSweepLow() != sweepLow)   { Print("FAIL: Sweep low mismatch"); passed = false; }
      if(mss.GetBullSweepTime() != sweepTime) { Print("FAIL: Sweep time mismatch"); passed = false; }
      if(mss.GetBullTriggerHigh() != 1.1050) { Print("FAIL: Trigger high mismatch"); passed = false; }

      if(passed) Print("PASS: TestArmBullishMSS_WithValidSwingHigh");
      return passed;
   }

   static bool TestArmBullishMSS_WithZeroSwingHigh()
   {
      CMSS mss;
      mss.Init("EURUSD", PERIOD_M15);

      double sweepLow = 1.1000;
      datetime sweepTime = D'2023.10.01 12:00';
      mss.ArmBullishMSS(sweepLow, sweepTime, 0.0);

      bool passed = true;
      if(mss.IsBullMSSPending())   { Print("FAIL: Expected BullMSSPending to be false when swingHigh is 0"); passed = false; }
      if(mss.IsBullMSSConfirmed()) { Print("FAIL: Expected BullMSSConfirmed to be false"); passed = false; }
      if(mss.GetSweepLow() != sweepLow)      { Print("FAIL: Sweep low mismatch"); passed = false; }
      if(mss.GetBullSweepTime() != sweepTime) { Print("FAIL: Sweep time mismatch"); passed = false; }

      if(passed) Print("PASS: TestArmBullishMSS_WithZeroSwingHigh");
      return passed;
   }
};
#endif
