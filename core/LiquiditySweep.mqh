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
protected:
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

   void DrawSweepLine(datetime fromTime, double price, datetime toTime, bool isBuySide, bool visible = true)
   {
      string name = "BG_LQSW_" + TimeToString(fromTime);
      ObjectCreate(0, name, OBJ_TREND, 0, fromTime, price, toTime, price);
      ObjectSetInteger(0, name, OBJPROP_RAY, false);
      ObjectSetInteger(0, name, OBJPROP_COLOR, isBuySide ? clrFireBrick : clrSeaGreen);
      ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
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

   int GetCount() const { return m_count; }
   int Count() const { return m_count; }
   EqualLevel GetLevel(int idx) const
   {
      EqualLevel lvl;
      ZeroMemory(lvl);
      if(idx >= 0 && idx < m_count) lvl = m_levels[idx];
      return lvl;
   }
   bool GetLevel(int idx, EqualLevel &lvl) const
   {
      if(idx >= 0 && idx < m_count)
      {
         lvl = m_levels[idx];
         return true;
      }
      return false;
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

   void ScanFractalLevels(int lookback = 200, int adjBars = 4, bool visible = true)
   {
      ObjectsDeleteAll(0, "BG_LQFC_");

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
         return;
      }

      int backwardLimit = lookback - adjBars;
      double highest = high_arr[1];
      double lowest = low_arr[1];

      for(int i = 1 + adjBars; i < backwardLimit; i++)
      {
         // Fractal high check
         bool isFractalHigh = true;
         for(int j = i - adjBars; j <= i + adjBars; j++)
         {
            if(j != i && high_arr[j] > high_arr[i]) { isFractalHigh = false; break; }
         }

         if(isFractalHigh && high_arr[i] > highest)
         {
            string objName = "BG_LQFC_H_" + TimeToString(time_arr[i]);
            ObjectCreate(0, objName, OBJ_TREND, 0, time_arr[i], high_arr[i], time_arr[0], high_arr[i]);
            ObjectSetInteger(0, objName, OBJPROP_RAY, false);
            ObjectSetInteger(0, objName, OBJPROP_COLOR, clrDarkGoldenrod);
            ObjectSetInteger(0, objName, OBJPROP_STYLE, STYLE_DOT);
            ObjectSetInteger(0, objName, OBJPROP_WIDTH, 1);
            ObjectSetInteger(0, objName, OBJPROP_BACK, true);
            ObjectSetInteger(0, objName, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, objName, OBJPROP_TIMEFRAMES, visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
         }

         // Fractal low check
         bool isFractalLow = true;
         for(int j = i - adjBars; j <= i + adjBars; j++)
         {
            if(j != i && low_arr[j] < low_arr[i]) { isFractalLow = false; break; }
         }

         if(isFractalLow && low_arr[i] < lowest)
         {
            string objName = "BG_LQFC_L_" + TimeToString(time_arr[i]);
            ObjectCreate(0, objName, OBJ_TREND, 0, time_arr[i], low_arr[i], time_arr[0], low_arr[i]);
            ObjectSetInteger(0, objName, OBJPROP_RAY, false);
            ObjectSetInteger(0, objName, OBJPROP_COLOR, clrDarkGoldenrod);
            ObjectSetInteger(0, objName, OBJPROP_STYLE, STYLE_DOT);
            ObjectSetInteger(0, objName, OBJPROP_WIDTH, 1);
            ObjectSetInteger(0, objName, OBJPROP_BACK, true);
            ObjectSetInteger(0, objName, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, objName, OBJPROP_TIMEFRAMES, visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
         }

         // Update back limits dynamically using ArrayMaximum/ArrayMinimum indices
         highest = high_arr[ArrayMaximum(high_arr, 1, i)];
         lowest = low_arr[ArrayMinimum(low_arr, 1, i)];
      }
   }

   void Update(bool visible = true)
   {
      ScanLevels(100);
      ScanFractalLevels(200, 4, visible);
   }

   // Returns true if current bar swept a buy-side liquidity level (wick above, close back inside)
   bool BuySideSweep(double &sweptLevel, double atr = 0.0, bool visible = true)
   {
      double high = iHigh(m_symbol, m_tf, 1);
      double close= iClose(m_symbol, m_tf, 1);
      double minPen = (atr > 0) ? atr * 0.3 : 3 * SymbolInfoDouble(m_symbol, SYMBOL_POINT);

      for(int i = 0; i < m_count; i++)
      {
         if(!m_levels[i].isBuySide || m_levels[i].swept) continue;
         double lvl = m_levels[i].price;
         // Wick pierced above level by at least minPen, but close came back below it
         if(high > lvl && (high - lvl) >= minPen && close < lvl)
         {
            m_levels[i].swept     = true;
            m_levels[i].sweepWick = high;
            m_lastSweepWick       = high;
            sweptLevel = lvl;
            DrawSweepLine(m_levels[i].time, lvl, iTime(m_symbol, m_tf, 1), true, visible);
            return true;
         }
      }
      return false;
   }

   double LastSweepWick() { return m_lastSweepWick; }
   void   RegisterLevel(double price, datetime t, bool isBuySide) { AddLevel(price, t, isBuySide); }

   // Returns true if current bar swept a sell-side liquidity level
   bool SellSideSweep(double &sweptLevel, double atr = 0.0, bool visible = true)
   {
      double low  = iLow(m_symbol,  m_tf, 1);
      double close= iClose(m_symbol, m_tf, 1);
      double minPen = (atr > 0) ? atr * 0.3 : 3 * SymbolInfoDouble(m_symbol, SYMBOL_POINT);

      for(int i = 0; i < m_count; i++)
      {
         if(m_levels[i].isBuySide || m_levels[i].swept) continue;
         double lvl = m_levels[i].price;
         // Wick pierced below level by at least minPen, but close came back above it
         if(low < lvl && (lvl - low) >= minPen && close > lvl)
         {
            m_levels[i].swept     = true;
            m_levels[i].sweepWick = low;
            m_lastSweepWick       = low;
            sweptLevel = lvl;
            DrawSweepLine(m_levels[i].time, lvl, iTime(m_symbol, m_tf, 1), false, visible);
            return true;
         }
      }
      return false;
   }
};
#endif
