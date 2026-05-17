//+------------------------------------------------------------------+
//| TestMSS.mqh — Tests for the Market Structure Shift module        |
//+------------------------------------------------------------------+
#pragma once
#include "../core/MSS.mqh"

// Mock class for CSwingStructure to simulate LastSwingHigh
class CMockSwingStructure : public CSwingStructure
{
private:
   double m_mockLastSwingHigh;

public:
   CMockSwingStructure() : m_mockLastSwingHigh(0) {}

   void SetMockLastSwingHigh(double price)
   {
      m_mockLastSwingHigh = price;
   }

   virtual double LastSwingHigh() override
   {
      return m_mockLastSwingHigh;
   }
};

// Test Runner Class
class CTestMSS
{
public:
   static bool RunAllTests()
   {
      bool allPassed = true;

      Print("Running Tests for MSS...");

      allPassed &= TestArmBullishMSS_WithValidSwingHigh();
      allPassed &= TestArmBullishMSS_WithZeroSwingHigh();

      if (allPassed)
         Print("All MSS tests PASSED!");
      else
         Print("Some MSS tests FAILED.");

      return allPassed;
   }

private:
   static bool TestArmBullishMSS_WithValidSwingHigh()
   {
      CMockSwingStructure mockSwing;
      CMSS mss;

      // Setup mock swing structure
      mockSwing.Init("EURUSD", PERIOD_M15);
      mockSwing.SetMockLastSwingHigh(1.1050);

      // Init MSS with mock
      mss.Init("EURUSD", PERIOD_M15, &mockSwing);

      // Arm Bullish MSS
      double sweepLow = 1.1000;
      datetime sweepTime = D'2023.10.01 12:00';
      mss.ArmBullishMSS(sweepLow, sweepTime);

      // Assertions
      bool passed = true;
      if (!mss.IsBullMSSPending()) { Print("FAIL: Expected BullMSSPending to be true"); passed = false; }
      if (mss.IsBullMSSConfirmed()) { Print("FAIL: Expected BullMSSConfirmed to be false"); passed = false; }
      if (mss.GetSweepLow() != sweepLow) { Print("FAIL: Sweep low mismatch"); passed = false; }
      if (mss.GetBullSweepTime() != sweepTime) { Print("FAIL: Sweep time mismatch"); passed = false; }
      if (mss.GetBullTriggerHigh() != 1.1050) { Print("FAIL: Trigger high mismatch"); passed = false; }

      if (passed) Print("PASS: TestArmBullishMSS_WithValidSwingHigh");
      return passed;
   }

   static bool TestArmBullishMSS_WithZeroSwingHigh()
   {
      CMockSwingStructure mockSwing;
      CMSS mss;

      // Setup mock swing structure (returns 0)
      mockSwing.Init("EURUSD", PERIOD_M15);
      mockSwing.SetMockLastSwingHigh(0.0);

      // Init MSS with mock
      mss.Init("EURUSD", PERIOD_M15, &mockSwing);

      // Arm Bullish MSS
      double sweepLow = 1.1000;
      datetime sweepTime = D'2023.10.01 12:00';
      mss.ArmBullishMSS(sweepLow, sweepTime);

      // Assertions
      bool passed = true;
      // When LastSwingHigh is 0, pending should be false
      if (mss.IsBullMSSPending()) { Print("FAIL: Expected BullMSSPending to be false when LastSwingHigh is 0"); passed = false; }
      if (mss.IsBullMSSConfirmed()) { Print("FAIL: Expected BullMSSConfirmed to be false"); passed = false; }
      if (mss.GetSweepLow() != sweepLow) { Print("FAIL: Sweep low mismatch"); passed = false; }
      if (mss.GetBullSweepTime() != sweepTime) { Print("FAIL: Sweep time mismatch"); passed = false; }

      if (passed) Print("PASS: TestArmBullishMSS_WithZeroSwingHigh");
      return passed;
   }
};
