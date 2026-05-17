//+------------------------------------------------------------------+
//| TestLiquiditySweep.mqh                                           |
//| Unit tests for LiquiditySweep array manipulation and tolerance   |
//+------------------------------------------------------------------+
#pragma once

#include "../core/LiquiditySweep.mqh"

// Simple mock for PipSize to enable testing without MT5 environment dependencies
class CLiquiditySweepTestable : public CLiquiditySweep
{
private:
   double m_mockPipSize;

   // Override the built-in PipSize logic for testing
   double PipSize()
   {
      return m_mockPipSize;
   }

public:
   CLiquiditySweepTestable() : m_mockPipSize(0.0001) {}

   void SetMockPipSize(double pipSize) { m_mockPipSize = pipSize; }

   // Expose AddLevel for testing
   void TestAddLevel(double price, datetime t, bool isBuySide)
   {
      AddLevel(price, t, isBuySide);
   }
};

// Test Runner Class
class CLiquiditySweepTests
{
public:
   static bool RunAllTests()
   {
      Print("Running LiquiditySweep Tests...");
      int passed = 0;
      int total = 6;

      if(TestBasicAdd()) passed++; else Print("FAIL: TestBasicAdd");
      if(TestToleranceDuplicate()) passed++; else Print("FAIL: TestToleranceDuplicate");
      if(TestToleranceOutside()) passed++; else Print("FAIL: TestToleranceOutside");
      if(TestDifferentSide()) passed++; else Print("FAIL: TestDifferentSide");
      if(TestMaxCapacity()) passed++; else Print("FAIL: TestMaxCapacity");
      if(TestShiftLogic()) passed++; else Print("FAIL: TestShiftLogic");

      Print("Tests Passed: ", passed, "/", total);
      return passed == total;
   }

private:
   static bool TestBasicAdd()
   {
      CLiquiditySweepTestable sweep;
      sweep.Init("EURUSD", PERIOD_H1, 10.0);
      sweep.SetMockPipSize(0.0001);

      sweep.TestAddLevel(1.1000, 1000000, true);
      return sweep.Count() == 1 && sweep.GetLevel(0).price == 1.1000 && sweep.GetLevel(0).isBuySide == true;
   }

   static bool TestToleranceDuplicate()
   {
      CLiquiditySweepTestable sweep;
      sweep.Init("EURUSD", PERIOD_H1, 10.0); // 10 pips tolerance
      sweep.SetMockPipSize(0.0001);

      sweep.TestAddLevel(1.1000, 1000000, true);
      // Add level 5 pips away (within 10 pips tolerance)
      sweep.TestAddLevel(1.1005, 1000001, true);

      return sweep.Count() == 1; // Should not have added the second level
   }

   static bool TestToleranceOutside()
   {
      CLiquiditySweepTestable sweep;
      sweep.Init("EURUSD", PERIOD_H1, 10.0); // 10 pips tolerance
      sweep.SetMockPipSize(0.0001);

      sweep.TestAddLevel(1.1000, 1000000, true);
      // Add level 15 pips away (outside 10 pips tolerance)
      sweep.TestAddLevel(1.1015, 1000001, true);

      return sweep.Count() == 2; // Should have added the second level
   }

   static bool TestDifferentSide()
   {
      CLiquiditySweepTestable sweep;
      sweep.Init("EURUSD", PERIOD_H1, 10.0);
      sweep.SetMockPipSize(0.0001);

      sweep.TestAddLevel(1.1000, 1000000, true);
      // Add level 5 pips away (within tolerance) BUT different side
      sweep.TestAddLevel(1.1005, 1000001, false);

      return sweep.Count() == 2; // Should add because isBuySide differs
   }

   static bool TestMaxCapacity()
   {
      CLiquiditySweepTestable sweep;
      sweep.Init("EURUSD", PERIOD_H1, 10.0);
      sweep.SetMockPipSize(0.0001);

      for(int i = 0; i < 10; i++)
      {
         // Space them out by 20 pips so they don't get deduped
         sweep.TestAddLevel(1.2000 + (i * 0.0020), 1000000, true);
      }
      return sweep.Count() == 10; // Capped at MAX_EQ_LEVELS (10)
   }

   static bool TestShiftLogic()
   {
      CLiquiditySweepTestable sweep;
      sweep.Init("EURUSD", PERIOD_H1, 10.0);
      sweep.SetMockPipSize(0.0001);

      for(int i = 0; i < 10; i++)
      {
         sweep.TestAddLevel(1.2000 + (i * 0.0020), 1000000, true);
      }

      double originalFirstPrice = sweep.GetLevel(0).price;

      // Add 11th level
      sweep.TestAddLevel(1.5000, 1000000, true);

      return sweep.Count() == 10 &&
             sweep.GetLevel(0).price != originalFirstPrice &&
             sweep.GetLevel(9).price == 1.5000;
   }
};
