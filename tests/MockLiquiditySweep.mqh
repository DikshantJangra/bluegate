//+------------------------------------------------------------------+
//| MockLiquiditySweep.mqh                                           |
//+------------------------------------------------------------------+
#pragma once
#include "../core/LiquiditySweep.mqh"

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
   virtual double GetPipSize() override
   {
      return m_mockPipSize;
   }

   virtual int GetBars() override
   {
      return m_mockBars;
   }

   virtual double GetHigh(int shift) override
   {
      if(shift >= 0 && shift < 100) return m_mockHighs[shift];
      return 0.0;
   }

   virtual double GetLow(int shift) override
   {
      if(shift >= 0 && shift < 100) return m_mockLows[shift];
      return 0.0;
   }

   virtual datetime GetTime(int shift) override
   {
      if(shift >= 0 && shift < 100) return m_mockTimes[shift];
      return 0;
   }

   virtual double GetClose(int shift) override
   {
      if(shift >= 0 && shift < 100) return m_mockCloses[shift];
      return 0.0;
   }

public:
   CMockLiquiditySweep()
   {
      m_mockBars = 100;
      m_mockPipSize = 0.0001; // 1 pip
      for(int i = 0; i < 100; i++)
      {
         m_mockHighs[i] = 1.0;
         m_mockLows[i] = 0.9;
         m_mockCloses[i] = 0.95;
         m_mockTimes[i] = (datetime)(1000000 + i * 3600);
      }
   }

   void SetMockData(int shift, double high, double low, double close)
   {
      if(shift >= 0 && shift < 100)
      {
         m_mockHighs[shift] = high;
         m_mockLows[shift] = low;
         m_mockCloses[shift] = close;
      }
   }

   void SetMockPipSize(double pipSize)
   {
      m_mockPipSize = pipSize;
   }

   void SetMockBars(int bars)
   {
      m_mockBars = bars;
   }
};
