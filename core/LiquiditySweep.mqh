//+------------------------------------------------------------------+
//| LiquiditySweep.mqh — Equal highs/lows + sweep detection         |
//+------------------------------------------------------------------+
#pragma once

#define MAX_EQ_LEVELS 10

struct EqualLevel
{
   double    price;
   datetime  time;
   bool      isBuySide;   // true = equal high (buy-side liquidity)
   bool      swept;
};

class CLiquiditySweep
{
protected:
   EqualLevel m_levels[MAX_EQ_LEVELS];
   int        m_count;
   string     m_symbol;
   ENUM_TIMEFRAMES m_tf;
   double     m_tolerancePips;

   virtual double GetPipSize()
   {
      int digits = (int)SymbolInfoInteger(m_symbol, SYMBOL_DIGITS);
      return (digits == 3 || digits == 5) ? 10 * SymbolInfoDouble(m_symbol, SYMBOL_POINT)
                                          :      SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   }

   virtual int GetBars()
   {
      return (int)SeriesInfoInteger(m_symbol, m_tf, SERIES_BARS_COUNT);
   }

   virtual double GetHigh(int shift)
   {
      return iHigh(m_symbol, m_tf, shift);
   }

   virtual double GetLow(int shift)
   {
      return iLow(m_symbol, m_tf, shift);
   }

   virtual datetime GetTime(int shift)
   {
      return iTime(m_symbol, m_tf, shift);
   }

   virtual double GetClose(int shift)
   {
      return iClose(m_symbol, m_tf, shift);
   }

   void AddLevel(double price, datetime t, bool isBuySide)
   {
      // Check if already tracked within tolerance
      double tol = m_tolerancePips * GetPipSize();
      for(int i = 0; i < m_count; i++)
         if(m_levels[i].isBuySide == isBuySide && MathAbs(m_levels[i].price - price) <= tol)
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
   CLiquiditySweep() : m_count(0), m_tolerancePips(10) {}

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
      double tol = m_tolerancePips * GetPipSize();
      int bars = GetBars();
      if(lookback > bars) lookback = bars;

      for(int i = 2; i < lookback; i++)
      {
         double hi = GetHigh(i);
         double lo = GetLow(i);
         datetime t = GetTime(i);

         // Compare with all prior bars in window for equal highs
         for(int j = i + 1; j < lookback && j < i + 50; j++)
         {
            double hi2 = GetHigh(j);
            double lo2 = GetLow(j);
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
      double tol  = m_tolerancePips * GetPipSize();
      double high = GetHigh(1);
      double close= GetClose(1);

      for(int i = 0; i < m_count; i++)
      {
         if(!m_levels[i].isBuySide || m_levels[i].swept) continue;
         double lvl = m_levels[i].price;
         // Wick pierced above level, but close came back below it
         if(high > lvl + tol && close < lvl)
         {
            m_levels[i].swept = true;
            sweptLevel = lvl;
            return true;
         }
      }
      return false;
   }

   // Returns true if current bar swept a sell-side liquidity level
   bool SellSideSweep(double &sweptLevel)
   {
      double tol  = m_tolerancePips * GetPipSize();
      double low  = GetLow(1);
      double close= GetClose(1);

      for(int i = 0; i < m_count; i++)
      {
         if(m_levels[i].isBuySide || m_levels[i].swept) continue;
         double lvl = m_levels[i].price;
         if(low < lvl - tol && close > lvl)
         {
            m_levels[i].swept = true;
            sweptLevel = lvl;
            return true;
         }
      }
      return false;
   }

   int Count() { return m_count; }
   EqualLevel GetLevel(int idx) { return m_levels[idx]; }
};
