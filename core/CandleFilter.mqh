//+------------------------------------------------------------------+
//| CandleFilter.mqh — Candlestick pattern detection                |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_CANDLE_FILTER_MQH
#define BLUEGATE_CANDLE_FILTER_MQH

enum CANDLE_PATTERN
{
   CP_NONE           = 0,
   CP_BULL_ENGULF    = 1,
   CP_HAMMER         = 2,
   CP_MORNING_STAR   = 3,
   CP_BEAR_ENGULF    = 4,
   CP_SHOOTING_STAR  = 5,
   CP_EVENING_STAR   = 6,
   CP_OB_RECLAIM_BULL   = 7,
   CP_OB_REJECTION_BEAR = 8
};

class CCandleFilter
{
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_tf;

   double Body(int bar)
   {
      return MathAbs(iClose(m_symbol, m_tf, bar) - iOpen(m_symbol, m_tf, bar));
   }

   double UpperWick(int bar)
   {
      return iHigh(m_symbol, m_tf, bar) - MathMax(iOpen(m_symbol, m_tf, bar), iClose(m_symbol, m_tf, bar));
   }

   double LowerWick(int bar)
   {
      return MathMin(iOpen(m_symbol, m_tf, bar), iClose(m_symbol, m_tf, bar)) - iLow(m_symbol, m_tf, bar);
   }

   bool IsBull(int bar) { return iClose(m_symbol, m_tf, bar) > iOpen(m_symbol, m_tf, bar); }
   bool IsBear(int bar) { return iClose(m_symbol, m_tf, bar) < iOpen(m_symbol, m_tf, bar); }

public:
   CCandleFilter() {}

   void Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_tf     = tf;
   }

   CANDLE_PATTERN Detect(int bar = 1)
   {
      double body  = Body(bar);
      double upper = UpperWick(bar);
      double lower = LowerWick(bar);

      // --- Single-bar patterns ---

      // Hammer (Pin Bar): lower wick > 2x body, small upper wick, bullish close preferred
      if(lower > 2.0 * body && upper < body * 0.5 && body > 0)
         return CP_HAMMER;

      // Shooting Star: upper wick > 2x body, small lower wick
      if(upper > 2.0 * body && lower < body * 0.5 && body > 0)
         return CP_SHOOTING_STAR;

      // --- Two-bar patterns ---
      if(bar + 1 < iBars(m_symbol, m_tf))
      {
         double prevBody = Body(bar + 1);

         // Bullish Engulfing: prev bearish, current bullish body engulfs prev body
         if(IsBull(bar) && IsBear(bar + 1) &&
            iOpen(m_symbol, m_tf, bar)  <= iClose(m_symbol, m_tf, bar + 1) &&
            iClose(m_symbol, m_tf, bar) >= iOpen(m_symbol, m_tf, bar + 1))
            return CP_BULL_ENGULF;

         // Bearish Engulfing: prev bullish, current bearish body engulfs prev body
         if(IsBear(bar) && IsBull(bar + 1) &&
            iOpen(m_symbol, m_tf, bar)  >= iClose(m_symbol, m_tf, bar + 1) &&
            iClose(m_symbol, m_tf, bar) <= iOpen(m_symbol, m_tf, bar + 1))
            return CP_BEAR_ENGULF;

         // Bullish OB Reclaim: current bull closes above previous bear high
         if(IsBull(bar) && IsBear(bar + 1) && iClose(m_symbol, m_tf, bar) > iHigh(m_symbol, m_tf, bar + 1))
            return CP_OB_RECLAIM_BULL;

         // Bearish OB Rejection: current bear closes below previous bull low
         if(IsBear(bar) && IsBull(bar + 1) && iClose(m_symbol, m_tf, bar) < iLow(m_symbol, m_tf, bar + 1))
            return CP_OB_REJECTION_BEAR;
      }

      // --- Three-bar patterns ---
      if(bar + 2 < iBars(m_symbol, m_tf))
      {
         // Morning Star: bar+2 bearish, bar+1 small body (indecision), bar bullish
         double midBody = Body(bar + 1);
         double b2Body  = Body(bar + 2);
         if(IsBear(bar + 2) && IsBull(bar) &&
            midBody < b2Body * 0.3 &&
            iClose(m_symbol, m_tf, bar) > (iOpen(m_symbol, m_tf, bar + 2) + iClose(m_symbol, m_tf, bar + 2)) / 2.0)
            return CP_MORNING_STAR;

         // Evening Star: bar+2 bullish, bar+1 small body, bar bearish
         if(IsBull(bar + 2) && IsBear(bar) &&
            midBody < b2Body * 0.3 &&
            iClose(m_symbol, m_tf, bar) < (iOpen(m_symbol, m_tf, bar + 2) + iClose(m_symbol, m_tf, bar + 2)) / 2.0)
            return CP_EVENING_STAR;
      }

      return CP_NONE;
   }

   // Returns true for any bullish confirmation pattern
   bool IsBullishConfirmation(int bar = 1)
   {
      CANDLE_PATTERN p = Detect(bar);
      return (p == CP_HAMMER || p == CP_BULL_ENGULF || p == CP_MORNING_STAR || p == CP_OB_RECLAIM_BULL);
   }

   // Returns true for any bearish confirmation pattern
   bool IsBearishConfirmation(int bar = 1)
   {
      CANDLE_PATTERN p = Detect(bar);
      return (p == CP_SHOOTING_STAR || p == CP_BEAR_ENGULF || p == CP_EVENING_STAR || p == CP_OB_REJECTION_BEAR);
   }
};
#endif
