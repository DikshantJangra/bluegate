//+------------------------------------------------------------------+
//| MSS.mqh — Market Structure Shift after liquidity sweep          |
//| v2: ATR-buffered confirmation + 20-bar timeout                  |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_MSS_MQH
#define BLUEGATE_MSS_MQH

class CMSS
{
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_tf;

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

   // ATR-gated confirmation: displacement candle body must close
   // at least atr * 0.3 above/below trigger before MSS is confirmed
   double   m_bullAtrRef;
   double   m_bearAtrRef;
   // Timeout: cancel armed setup after 20 bars
   datetime m_bullArmTime;
   datetime m_bearArmTime;

public:
   CMSS() : m_bullMSSPending(false), m_bullMSSConfirmed(false), m_bearMSSPending(false), m_bearMSSConfirmed(false),
            m_triggerHigh(0), m_triggerLow(0), m_sweepWickLow(0), m_sweepWickHigh(0), m_bullSweepTime(0), m_bearSweepTime(0),
            m_bullAtrRef(0), m_bearAtrRef(0), m_bullArmTime(0), m_bearArmTime(0) {}

   void Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_tf     = tf;
   }

   // Call after a sell-side sweep confirmed — arm the bullish MSS watch
   // atrRef: current ATR value used for confirmation buffer
   void ArmBullishMSS(double sweepLow, datetime sweepTime, double swingHigh, double atrRef = 0)
   {
      m_triggerHigh      = swingHigh;
      m_bullMSSPending   = (m_triggerHigh > 0);
      m_bullMSSConfirmed = false;
      m_sweepWickLow     = sweepLow;
      m_bullSweepTime    = sweepTime;
      m_bullAtrRef       = atrRef;
      m_bullArmTime      = TimeCurrent();
   }

   // Call after a buy-side sweep confirmed — arm the bearish MSS watch
   void ArmBearishMSS(double sweepHigh, datetime sweepTime, double swingLow, double atrRef = 0)
   {
      m_triggerLow       = swingLow;
      m_bearMSSPending   = (m_triggerLow > 0);
      m_bearMSSConfirmed = false;
      m_sweepWickHigh    = sweepHigh;
      m_bearSweepTime    = sweepTime;
      m_bearAtrRef       = atrRef;
      m_bearArmTime      = TimeCurrent();
   }

   void ResetBullish() { m_bullMSSPending = false; m_bullMSSConfirmed = false; }
   void ResetBearish() { m_bearMSSPending = false; m_bearMSSConfirmed = false; }

   void Update(double lsh, double lsl)
   {
      int tfSeconds = PeriodSeconds(m_tf);
      double curClose = iClose(m_symbol, m_tf, 1);

      // — Bullish MSS —
      if(m_bullMSSPending && !m_bullMSSConfirmed)
      {
         // 20-bar timeout: stale setup cancels automatically
         if(m_bullArmTime > 0 && (TimeCurrent() - m_bullArmTime) > 20 * tfSeconds)
         {
            ResetBullish();
         }
         else
         {
            // Require body close > triggerHigh + 15% ATR buffer for conviction
            double requiredClose = m_triggerHigh + (m_bullAtrRef > 0 ? m_bullAtrRef * 0.15 : 0);
            if(curClose > requiredClose)
               m_bullMSSConfirmed = true;
         }
      }

      // — Bearish MSS —
      if(m_bearMSSPending && !m_bearMSSConfirmed)
      {
         // 20-bar timeout
         if(m_bearArmTime > 0 && (TimeCurrent() - m_bearArmTime) > 20 * tfSeconds)
         {
            ResetBearish();
         }
         else
         {
            // Require body close < triggerLow - 15% ATR buffer
            double requiredClose = m_triggerLow - (m_bearAtrRef > 0 ? m_bearAtrRef * 0.15 : 0);
            if(curClose < requiredClose)
               m_bearMSSConfirmed = true;
         }
      }

      // Invalidation: if price drops below sweep low, cancel the bullish setup
      if(m_bullMSSPending && m_sweepWickLow > 0 && curClose < m_sweepWickLow)
         ResetBullish();

      // Invalidation: if price rises above sweep high, cancel the bearish setup
      if(m_bearMSSPending && m_sweepWickHigh > 0 && curClose > m_sweepWickHigh)
         ResetBearish();
   }

   bool IsBullMSSConfirmed() { return m_bullMSSConfirmed; }
   bool IsBearMSSConfirmed() { return m_bearMSSConfirmed; }

   bool IsBullMSSPending() { return m_bullMSSPending; }
   bool IsBearMSSPending() { return m_bearMSSPending; }

   double GetBullTriggerHigh() { return m_triggerHigh; }
   double GetBearTriggerLow()  { return m_triggerLow; }

   double GetSweepLow()  { return m_sweepWickLow; }
   double GetSweepHigh() { return m_sweepWickHigh; }
   datetime GetBullSweepTime() { return m_bullSweepTime; }
   datetime GetBearSweepTime() { return m_bearSweepTime; }

   string GetSymbol() { return m_symbol; }
   ENUM_TIMEFRAMES GetTimeframe() { return m_tf; }
};
#endif
