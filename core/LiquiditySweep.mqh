//+------------------------------------------------------------------+
//| LiquiditySweep.mqh — Equal highs/lows + sweep detection         |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_LIQUIDITY_SWEEP_MQH
#define BLUEGATE_LIQUIDITY_SWEEP_MQH

#define MAX_EQ_LEVELS 10

struct EqualLevel
{
   double    price;
   datetime  time;
   bool      isBuySide;   // true = equal high (buy-side liquidity)
   bool      swept;
   double    sweepWick;   // wick extreme of the sweep candle (iLow for sell-side, iHigh for buy-side)
};

class CLiquiditySweep
{
private:
   EqualLevel m_levels[MAX_EQ_LEVELS];
   int        m_count;
   string     m_symbol;
   ENUM_TIMEFRAMES m_tf;
   double     m_tolerancePips;
   double     m_lastSweepWick;

   double PipSize()
   {
      int digits = (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
      return (digits == 3 || digits == 5) ? 10 * SymbolInfoDouble(m_symbol, SYMBOL_POINT)
                                          :      SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   }

   void AddLevel(double price, datetime t, bool isBuySide)
   {
      // Check if already tracked within tolerance
      double tol = m_tolerancePips * PipSize();
      for(int i = 0; i < m_count; i++)
         if(!m_levels[i].swept && m_levels[i].isBuySide == isBuySide && MathAbs(m_levels[i].price - price) <= tol)
            return;

      if(m_count < MAX_EQ_LEVELS)
      {
         m_levels[m_count].price      = price;
         m_levels[m_count].time       = t;
         m_levels[m_count].isBuySide  = isBuySide;
         m_levels[m_count].swept      = false;
         m_count++;
      }
      else
      {
         // Shift oldest out
         for(int i = 0; i < MAX_EQ_LEVELS - 1; i++)
            m_levels[i] = m_levels[i+1];
         m_levels[MAX_EQ_LEVELS-1].price     = price;
         m_levels[MAX_EQ_LEVELS-1].time      = t;
         m_levels[MAX_EQ_LEVELS-1].isBuySide = isBuySide;
         m_levels[MAX_EQ_LEVELS-1].swept     = false;
      }
   }

public:
   CLiquiditySweep() : m_count(0), m_tolerancePips(10), m_lastSweepWick(0) {}

   void Init(string symbol, ENUM_TIMEFRAMES tf, double tolerancePips = 10)
   {
      m_symbol        = symbol;
      m_tf            = tf;
      m_tolerancePips = tolerancePips;
      m_count         = 0;
   }

   // Scan last N bars to build equal-high / equal-low registry
   void ScanLevels(int lookback = 100)
   {
      double tol = m_tolerancePips * PipSize();
      int bars = (int)SeriesInfoInteger(m_symbol, m_tf, SERIES_BARS_COUNT);
      if(lookback > bars) lookback = bars;

      double high_arr[];
      double low_arr[];
      datetime time_arr[];

      ArraySetAsSeries(high_arr, true);
      ArraySetAsSeries(low_arr, true);
      ArraySetAsSeries(time_arr, true);

      if(CopyHigh(m_symbol, m_tf, 0, lookback, high_arr) < lookback ||
         CopyLow(m_symbol, m_tf, 0, lookback, low_arr) < lookback ||
         CopyTime(m_symbol, m_tf, 0, lookback, time_arr) < lookback)
      {
         return; // Data not ready
      }

      for(int i = 2; i < lookback; i++)
      {
         double hi = high_arr[i];
         double lo = low_arr[i];
         datetime t = time_arr[i];

         // Compare with all prior bars in window for equal highs
         for(int j = i + 1; j < lookback && j < i + 50; j++)
         {
            double hi2 = high_arr[j];
            double lo2 = low_arr[j];
            if(MathAbs(hi - hi2) <= tol) AddLevel((hi + hi2) / 2, t, true);
            if(MathAbs(lo - lo2) <= tol) AddLevel((lo + lo2) / 2, t, false);
         }
      }
   }

   void Update()
   {
      ScanLevels(100);
   }

   // Returns true if current bar swept a buy-side liquidity level (wick above, close back inside)
   bool BuySideSweep(double &sweptLevel)
   {
      double tol  = m_tolerancePips * PipSize();
      double high = iHigh(m_symbol, m_tf, 1);
      double close= iClose(m_symbol, m_tf, 1);

      for(int i = 0; i < m_count; i++)
      {
         if(!m_levels[i].isBuySide || m_levels[i].swept) continue;
         double lvl = m_levels[i].price;
         // Wick pierced above level, but close came back below it
         if(high > lvl + tol && close < lvl)
         {
            m_levels[i].swept     = true;
            m_levels[i].sweepWick = high;
            m_lastSweepWick       = high;
            sweptLevel = lvl;
            return true;
         }
      }
      return false;
   }

   double LastSweepWick() { return m_lastSweepWick; }
   void   RegisterLevel(double price, datetime t, bool isBuySide) { AddLevel(price, t, isBuySide); }

   // Returns true if current bar swept a sell-side liquidity level
   bool SellSideSweep(double &sweptLevel)
   {
      double tol  = m_tolerancePips * PipSize();
      double low  = iLow(m_symbol,  m_tf, 1);
      double close= iClose(m_symbol, m_tf, 1);

      for(int i = 0; i < m_count; i++)
      {
         if(m_levels[i].isBuySide || m_levels[i].swept) continue;
         double lvl = m_levels[i].price;
         if(low < lvl - tol && close > lvl)
         {
            m_levels[i].swept     = true;
            m_levels[i].sweepWick = low;
            m_lastSweepWick       = low;
            sweptLevel = lvl;
            return true;
         }
      }
      return false;
   }
};
#endif
