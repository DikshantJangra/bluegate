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
   bool m_bearMSSPending;   // sweep of buy-side happened, watching for break below swing low
   double m_triggerHigh;    // swing high to break for bullish MSS
   double m_triggerLow;     // swing low to break for bearish MSS

public:
   CMSS() : m_bullMSSPending(false), m_bearMSSPending(false),
            m_triggerHigh(0), m_triggerLow(0) {}

   void Init(string symbol, ENUM_TIMEFRAMES tf, CSwingStructure *swing)
   {
      m_symbol = symbol;
      m_tf     = tf;
      m_swing  = swing;
   }

   // Call after a sell-side sweep confirmed — arm the bullish MSS watch
   void ArmBullishMSS()
   {
      m_triggerHigh    = m_swing->LastSwingHigh();
      m_bullMSSPending = (m_triggerHigh > 0);
   }

   // Call after a buy-side sweep confirmed — arm the bearish MSS watch
   void ArmBearishMSS()
   {
      m_triggerLow     = m_swing->LastSwingLow();
      m_bearMSSPending = (m_triggerLow > 0);
   }

   void Update()
   {
      // Re-arm automatically from swing module each tick
      double lsh = m_swing->LastSwingHigh();
      double lsl = m_swing->LastSwingLow();
      if(m_bullMSSPending && lsh > 0) m_triggerHigh = lsh;
      if(m_bearMSSPending && lsl > 0) m_triggerLow  = lsl;
   }

   // Returns true on the bar that closes above the most recent swing high (bullish MSS)
   bool BullishMSS()
   {
      if(!m_bullMSSPending || m_triggerHigh <= 0) return false;
      double close = iClose(m_symbol, m_tf, 1);
      if(close > m_triggerHigh)
      {
         m_bullMSSPending = false;
         return true;
      }
      return false;
   }

   // Returns true on the bar that closes below the most recent swing low (bearish MSS)
   bool BearishMSS()
   {
      if(!m_bearMSSPending || m_triggerLow <= 0) return false;
      double close = iClose(m_symbol, m_tf, 1);
      if(close < m_triggerLow)
      {
         m_bearMSSPending = false;
         return true;
      }
      return false;
   }

   bool IsBullMSSArmed() { return m_bullMSSPending; }
   bool IsBearMSSArmed() { return m_bearMSSPending; }
   double TriggerHigh()  { return m_triggerHigh; }
   double TriggerLow()   { return m_triggerLow; }
};
