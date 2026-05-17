#include "../mql5_mock.h"
#include "../core/LiquiditySweep.mqh"
#include <iostream>

class CMockLiquiditySweep : public CLiquiditySweep
{
private:
   double   m_mockHighs[100];
   double   m_mockLows[100];
   double   m_mockCloses[100];
   datetime m_mockTimes[100];
   int      m_mockBars;
   double   m_mockPipSize;

protected:
   virtual double GetPipSize() override { return m_mockPipSize; }
   virtual int GetBars() override { return m_mockBars; }
   virtual double GetHigh(int shift) override { return (shift >= 0 && shift < 100) ? m_mockHighs[shift] : 0.0; }
   virtual double GetLow(int shift) override { return (shift >= 0 && shift < 100) ? m_mockLows[shift] : 0.0; }
   virtual datetime GetTime(int shift) override { return (shift >= 0 && shift < 100) ? m_mockTimes[shift] : 0; }
   virtual double GetClose(int shift) override { return (shift >= 0 && shift < 100) ? m_mockCloses[shift] : 0.0; }

public:
   CMockLiquiditySweep()
   {
      m_mockBars = 100;
      m_mockPipSize = 0.0001; // 1 pip
      for(int i = 0; i < 100; i++) { m_mockHighs[i]=0; m_mockLows[i]=0; m_mockCloses[i]=0; m_mockTimes[i]=0; }
   }
   void SetMockData(int shift, double high, double low, double close)
   {
      if(shift >= 0 && shift < 100) { m_mockHighs[shift]=high; m_mockLows[shift]=low; m_mockCloses[shift]=close; }
   }
   void SetMockPipSize(double pipSize) { m_mockPipSize = pipSize; }
   void SetMockBars(int bars) { m_mockBars = bars; }
   void ResetCount() { m_count = 0; }
};

void TestScanLevels_FindsEqualHighs()
{
   CMockLiquiditySweep ls;
   ls.Init("EURUSD", PERIOD_H1, 10);
   ls.SetMockPipSize(0.0001); // 1 pip

   for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

   ls.SetMockData(5, 1.1000, 1.0900, 1.0950);
   ls.SetMockData(10, 1.1005, 1.0900, 1.0950);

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
      std::cout << "TestScanLevels_FindsEqualHighs: PASSED" << std::endl;
   else
      std::cout << "TestScanLevels_FindsEqualHighs: FAILED" << std::endl;
}

void TestScanLevels_ToleranceLogic()
{
   CMockLiquiditySweep ls;
   ls.Init("EURUSD", PERIOD_H1, 10); // 10 pips tolerance
   ls.SetMockPipSize(0.0001); // 1 pip

   for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

   ls.SetMockData(5, 1.1000, 1.0900, 1.0950);
   ls.SetMockData(10, 1.1015, 1.0800, 1.0950);

   ls.ScanLevels(20);

   if(ls.Count() == 0)
   {
      ls.ResetCount();
      // Also check lows that ARE in tolerance
      for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

      ls.SetMockData(15, 1.1000, 1.0800, 1.0850);
      ls.SetMockData(20, 1.1015, 1.0805, 1.0850);
      ls.ScanLevels(30);

      if(ls.Count() == 1 && !ls.GetLevel(0).isBuySide)
         std::cout << "TestScanLevels_ToleranceLogic: PASSED" << std::endl;
      else
         std::cout << "TestScanLevels_ToleranceLogic: FAILED (found wrong side or count: " << ls.Count() << ")" << std::endl;
   }
   else
   {
      std::cout << "TestScanLevels_ToleranceLogic: FAILED (found levels outside tolerance)" << std::endl;
   }
}

void TestScanLevels_ArrayShifting()
{
   CMockLiquiditySweep ls;
   ls.Init("EURUSD", PERIOD_H1, 10);
   ls.SetMockPipSize(0.0001); // 1 pip

   for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

   for(int i = 2; i < 30; i += 2)
   {
       double price = 1.1000 + i * 0.0010;
       ls.SetMockData(i, price, 1.0 - i*0.01, 1.0);
       ls.SetMockData(i+1, price, 1.0 - (i+1)*0.01, 1.0);
   }

   ls.ScanLevels(40);

   if(ls.Count() == 10) // MAX_EQ_LEVELS
      std::cout << "TestScanLevels_ArrayShifting: PASSED" << std::endl;
   else
      std::cout << "TestScanLevels_ArrayShifting: FAILED (count=" << ls.Count() << ")" << std::endl;
}

void TestBuySideSweep()
{
   CMockLiquiditySweep ls;
   ls.Init("EURUSD", PERIOD_H1, 10);
   ls.SetMockPipSize(0.0001); // 1 pip

   for(int i = 0; i < 100; i++) ls.SetMockData(i, 2.0 + i*0.1, 0.5 + i*0.1, 1.0 + i*0.1);

   ls.SetMockData(5, 1.1000, 1.0900, 1.0950);
   ls.SetMockData(10, 1.1000, 1.0900, 1.0950);
   ls.ScanLevels(20);

   ls.SetMockData(1, 1.1020, 1.0900, 1.0990); // high > 1.1010, close < 1.1000

   double sweptLvl = 0;
   bool swept = ls.BuySideSweep(sweptLvl);

   if(swept && MathAbs(sweptLvl - 1.1000) < 0.00001)
      std::cout << "TestBuySideSweep: PASSED" << std::endl;
   else
      std::cout << "TestBuySideSweep: FAILED" << std::endl;
}

int main()
{
   std::cout << "Running LiquiditySweep Tests..." << std::endl;
   TestScanLevels_FindsEqualHighs();
   TestScanLevels_ToleranceLogic();
   TestScanLevels_ArrayShifting();
   TestBuySideSweep();
   return 0;
}
