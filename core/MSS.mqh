//+------------------------------------------------------------------+
//| MSS.mqh — Market Structure Shift after liquidity sweep          |
//+------------------------------------------------------------------+
#pragma once
#include "SwingStructure.mqh"

class CMSS
{
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_tf;
   CSwingStructure *m_swing;

   bool m_bullMSSPending;   // sweep of sell-side happened, watching for break above swing high
   bool m_bullMSSConfirmed; // break above swing high confirmed
   bool m_bearMSSPending;   // sweep of buy-side happened, watching for break below swing low
   bool m_bearMSSConfirmed; // break below swing low confirmed
   
   double m_triggerHigh;    // swing high to break for bullish MSS
   double m_triggerLow;     // swing low to break for bearish MSS
   
   double m_sweepWickLow;
   double m_sweepWickHigh;
   datetime m_bullSweepTime;
   datetime m_bearSweepTime;

public:
   CMSS() : m_bullMSSPending(false), m_bullMSSConfirmed(false), m_bearMSSPending(false), m_bearMSSConfirmed(false),
            m_triggerHigh(0), m_triggerLow(0), m_sweepWickLow(0), m_sweepWickHigh(0), m_bullSweepTime(0), m_bearSweepTime(0) {}

   void Init(string symbol, ENUM_TIMEFRAMES tf, CSwingStructure *swing)
   {
      m_symbol = symbol;
      m_tf     = tf;
      m_swing  = swing;
   }

   // Call after a sell-side sweep confirmed — arm the bullish MSS watch
   void ArmBullishMSS(double sweepLow, datetime sweepTime)
   {
      m_triggerHigh      = m_swing->LastSwingHigh();
      m_bullMSSPending   = (m_triggerHigh > 0);
      m_bullMSSConfirmed = false;
      m_sweepWickLow     = sweepLow;
      m_bullSweepTime    = sweepTime;
   }

   // Call after a buy-side sweep confirmed — arm the bearish MSS watch
   void ArmBearishMSS(double sweepHigh, datetime sweepTime)
   {
      m_triggerLow       = m_swing->LastSwingLow();
      m_bearMSSPending   = (m_triggerLow > 0);
      m_bearMSSConfirmed = false;
      m_sweepWickHigh    = sweepHigh;
      m_bearSweepTime    = sweepTime;
   }

   void ResetBullish() { m_bullMSSPending = false; m_bullMSSConfirmed = false; }
   void ResetBearish() { m_bearMSSPending = false; m_bearMSSConfirmed = false; }

   void Update()
   {
      // Re-arm automatically from swing module each tick if not yet confirmed
      double lsh = m_swing->LastSwingHigh();
      double lsl = m_swing->LastSwingLow();
      if(m_bullMSSPending && !m_bullMSSConfirmed && lsh > 0) m_triggerHigh = lsh;
      if(m_bearMSSPending && !m_bearMSSConfirmed && lsl > 0) m_triggerLow  = lsl;

      if(m_bullMSSPending && !m_bullMSSConfirmed)
      {
         if(iClose(m_symbol, m_tf, 1) > m_triggerHigh)
            m_bullMSSConfirmed = true;
      }
      
      if(m_bearMSSPending && !m_bearMSSConfirmed)
      {
         if(iClose(m_symbol, m_tf, 1) < m_triggerLow)
            m_bearMSSConfirmed = true;
      }

      // Invalidation: if price drops below sweep low, cancel the bullish setup
      if(m_bullMSSPending && m_sweepWickLow > 0 && iClose(m_symbol, m_tf, 1) < m_sweepWickLow)
         ResetBullish();

      // Invalidation: if price rises above sweep high, cancel the bearish setup
      if(m_bearMSSPending && m_sweepWickHigh > 0 && iClose(m_symbol, m_tf, 1) > m_sweepWickHigh)
         ResetBearish();
   }

   bool IsBullMSSConfirmed() { return m_bullMSSConfirmed; }
   bool IsBearMSSConfirmed() { return m_bearMSSConfirmed; }
   
   bool IsBullMSSPending() { return m_bullMSSPending; }
   bool IsBearMSSPending() { return m_bearMSSPending; }

   double GetBullTriggerHigh() { return m_triggerHigh; }
   double GetBearTriggerLow() { return m_triggerLow; }

   double GetSweepLow()  { return m_sweepWickLow; }
   double GetSweepHigh() { return m_sweepWickHigh; }
   datetime GetBullSweepTime() { return m_bullSweepTime; }
   datetime GetBearSweepTime() { return m_bearSweepTime; }

   // Test Getters
   string GetSymbol() { return m_symbol; }
   ENUM_TIMEFRAMES GetTimeframe() { return m_tf; }
   CSwingStructure* GetSwing() { return m_swing; }
};
