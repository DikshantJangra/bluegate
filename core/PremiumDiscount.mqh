//+------------------------------------------------------------------+
//| PremiumDiscount.mqh — Premium/Discount ranges + equilibrium     |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_PREMIUM_DISCOUNT_MQH
#define BLUEGATE_PREMIUM_DISCOUNT_MQH

class CPremiumDiscount
{
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_tf;
   double          m_rangeHigh;
   double          m_rangeLow;
   double          m_equilibrium;

   string PremiumObj()    { return "BG_PD_PREM"; }
   string DiscountObj()   { return "BG_PD_DISC"; }
   string EqLineObj()     { return "BG_PD_EQ"; }
   string PremLabelObj()  { return "BG_PD_LBL_P"; }
   string DiscLabelObj()  { return "BG_PD_LBL_D"; }

public:
   CPremiumDiscount() : m_rangeHigh(0), m_rangeLow(0), m_equilibrium(0) {}

   void Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_tf     = tf;
   }

   double RangeHigh()   const { return m_rangeHigh; }
   double RangeLow()    const { return m_rangeLow; }
   double Equilibrium() const { return m_equilibrium; }

   bool IsPremium(double price)  const { return m_equilibrium > 0 && price > m_equilibrium; }
   bool IsDiscount(double price) const { return m_equilibrium > 0 && price < m_equilibrium; }

   void Update(ENUM_TIMEFRAMES rangeTF)
   {
      // Calculate range high/low from past 5 bars of specified TF (e.g. Daily or H4)
      int bars = (int)SeriesInfoInteger(m_symbol, rangeTF, SERIES_BARS_COUNT);
      if(bars < 5) return;

      m_rangeHigh = iHigh(m_symbol, rangeTF, iHighest(m_symbol, rangeTF, MODE_HIGH, 5, 0));
      m_rangeLow  = iLow(m_symbol,  rangeTF, iLowest(m_symbol,  rangeTF, MODE_LOW,  5, 0));
      m_equilibrium = (m_rangeHigh + m_rangeLow) / 2.0;
   }

   void Draw(bool visible = true)
   {
      Cleanup();

      if(m_equilibrium <= 0) return;

      datetime t1 = iTime(m_symbol, Period(), MathMin(100, (int)SeriesInfoInteger(m_symbol, Period(), SERIES_BARS_COUNT) - 1));
      datetime t2 = iTime(m_symbol, Period(), 0) + PeriodSeconds(Period()) * 50;

      // Draw Premium Background
      string premName = PremiumObj();
      ObjectCreate(0, premName, OBJ_RECTANGLE, 0, t1, m_rangeHigh, t2, m_equilibrium);
      ObjectSetInteger(0, premName, OBJPROP_COLOR,     C'255,242,242'); // soft pink/rose
      ObjectSetInteger(0, premName, OBJPROP_FILL,      true);
      ObjectSetInteger(0, premName, OBJPROP_BACK,      true);
      ObjectSetInteger(0, premName, OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0, premName, OBJPROP_TIMEFRAMES,visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);

      // Draw Discount Background
      string discName = DiscountObj();
      ObjectCreate(0, discName, OBJ_RECTANGLE, 0, t1, m_equilibrium, t2, m_rangeLow);
      ObjectSetInteger(0, discName, OBJPROP_COLOR,     C'242,255,242'); // soft green
      ObjectSetInteger(0, discName, OBJPROP_FILL,      true);
      ObjectSetInteger(0, discName, OBJPROP_BACK,      true);
      ObjectSetInteger(0, discName, OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0, discName, OBJPROP_TIMEFRAMES,visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);

      // Draw Equilibrium Line
      string eqLineName = EqLineObj();
      ObjectCreate(0, eqLineName, OBJ_TREND, 0, t1, m_equilibrium, t2, m_equilibrium);
      ObjectSetInteger(0, eqLineName, OBJPROP_RAY,        false);
      ObjectSetInteger(0, eqLineName, OBJPROP_COLOR,      clrDarkGoldenrod);
      ObjectSetInteger(0, eqLineName, OBJPROP_STYLE,      STYLE_DASHDOT);
      ObjectSetInteger(0, eqLineName, OBJPROP_WIDTH,      1);
      ObjectSetInteger(0, eqLineName, OBJPROP_BACK,       true);
      ObjectSetInteger(0, eqLineName, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, eqLineName, OBJPROP_TIMEFRAMES, visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);

      // Draw Text Labels
      string premLbl = PremLabelObj();
      datetime lblTime = iTime(m_symbol, Period(), 0) + PeriodSeconds(Period()) * 5;
      ObjectCreate(0, premLbl, OBJ_TEXT, 0, lblTime, m_rangeHigh - (m_rangeHigh - m_equilibrium)*0.1);
      ObjectSetString(0,  premLbl, OBJPROP_TEXT,      "PREMIUM");
      ObjectSetInteger(0, premLbl, OBJPROP_COLOR,     clrFireBrick);
      ObjectSetInteger(0, premLbl, OBJPROP_FONTSIZE,  7);
      ObjectSetString(0,  premLbl, OBJPROP_FONT,      "Segoe UI");
      ObjectSetInteger(0, premLbl, OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0, premLbl, OBJPROP_TIMEFRAMES,visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);

      string discLbl = DiscLabelObj();
      ObjectCreate(0, discLbl, OBJ_TEXT, 0, lblTime, m_rangeLow + (m_equilibrium - m_rangeLow)*0.1);
      ObjectSetString(0,  discLbl, OBJPROP_TEXT,      "DISCOUNT");
      ObjectSetInteger(0, discLbl, OBJPROP_COLOR,     clrSeaGreen);
      ObjectSetInteger(0, discLbl, OBJPROP_FONTSIZE,  7);
      ObjectSetString(0,  discLbl, OBJPROP_FONT,      "Segoe UI");
      ObjectSetInteger(0, discLbl, OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0, discLbl, OBJPROP_TIMEFRAMES,visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);

      ChartRedraw(0);
   }

   void Cleanup()
   {
      ObjectDelete(0, PremiumObj());
      ObjectDelete(0, DiscountObj());
      ObjectDelete(0, EqLineObj());
      ObjectDelete(0, PremLabelObj());
      ObjectDelete(0, DiscLabelObj());
   }
};

#endif
