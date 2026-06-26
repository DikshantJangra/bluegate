//+------------------------------------------------------------------+
//| FVG.mqh — Fair Value Gap detection + chart drawing              |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_FVG_MQH
#define BLUEGATE_FVG_MQH

#define MAX_FVGS 50

enum ENUM_FVG_TYPE { FVG_NONE, FVG_BULL, FVG_BEAR };

struct FVGZone
{
   double        top;
   double        bottom;
   double        midpoint;
   datetime      time;
   ENUM_FVG_TYPE type;
   bool          filled;
   long          rectName;   // object name hash
};

class CFVG
{
private:
   FVGZone  m_fvgs[MAX_FVGS];
   int      m_count;
   string   m_symbol;
   ENUM_TIMEFRAMES m_tf;
   bool     m_drawObjects;
   int      m_objCounter;

   string ObjName(int id)
   {
      return "BG_FVG_" + IntegerToString(id);
   }

   void DrawRect(int idx, bool visible = true)
   {
      if(!m_drawObjects) return;
      string name = ObjName(idx);
      color  clr  = (m_fvgs[idx].type == FVG_BULL) ? 0x3C2800 : 0x140A3C;
      datetime t2 = m_fvgs[idx].time + PeriodSeconds(m_tf) * 20;
      ObjectCreate(0, name, OBJ_RECTANGLE, 0,
                   m_fvgs[idx].time, m_fvgs[idx].top,
                   t2,               m_fvgs[idx].bottom);
      ObjectSetInteger(0, name, OBJPROP_COLOR,   clr);
      ObjectSetInteger(0, name, OBJPROP_STYLE,   STYLE_SOLID);
      ObjectSetInteger(0, name, OBJPROP_WIDTH,   1);
      ObjectSetInteger(0, name, OBJPROP_FILL,    true);
      ObjectSetInteger(0, name, OBJPROP_BACK,    true);
      ObjectSetDouble(0,  name, OBJPROP_PRICE,   m_fvgs[idx].top);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
   }

   void ExtendOrDeleteRect(int idx, int startShift = 1)
   {
      if(!m_drawObjects) return;
      string name = ObjName(idx);
      if(m_fvgs[idx].filled)
         ObjectDelete(0, name);
      else
      {
         datetime t2 = iTime(m_symbol, m_tf, MathMax(0, startShift - 1)) + PeriodSeconds(m_tf) * 20;
         ObjectMove(0, name, 1, t2, m_fvgs[idx].bottom);
      }
   }

public:
   CFVG() : m_count(0), m_drawObjects(true), m_objCounter(0) {}

   void Init(string symbol, ENUM_TIMEFRAMES tf, bool draw = true)
   {
      m_symbol      = symbol;
      m_tf          = tf;
      m_drawObjects = draw;
      m_count       = 0;
   }

   string Symbol() { return m_symbol; }
   ENUM_TIMEFRAMES Timeframe() { return m_tf; }
   bool IsDrawObjects() { return m_drawObjects; }

   int GetCount() const { return m_count; }
   int Count() const { return m_count; }
   bool GetFVG(int idx, FVGZone &fvg) const
   {
      if(idx >= 0 && idx < m_count)
      {
         fvg = m_fvgs[idx];
         return true;
      }
      return false;
   }

   void AddFVG(FVGZone &fvg, bool visible = true)
   {
      if(m_count < MAX_FVGS)
      {
         m_fvgs[m_count] = fvg;
         DrawRect(m_count, visible);
         m_count++;
      }
      else
      {
         for(int i = 0; i < MAX_FVGS - 1; i++)
            m_fvgs[i] = m_fvgs[i+1];
         m_fvgs[MAX_FVGS-1] = fvg;
         DrawRect(MAX_FVGS-1, visible);
      }
   }

   void Update(bool visible = true, double atr = 0, int startShift = 1)
   {
      // Use bar[startShift + 1] as displacement (all three bars confirmed: startShift + 2, startShift + 1, startShift)
      // Bullish FVG: gap between bar[startShift + 2].high and bar[startShift].low, bar[startShift + 1] strong bull
      // Bearish FVG: gap between bar[startShift + 2].low  and bar[startShift].high, bar[startShift + 1] strong bear

      double c2_open  = iOpen(m_symbol,  m_tf, startShift + 1);
      double c2_close = iClose(m_symbol, m_tf, startShift + 1);
      double c2_body  = MathAbs(c2_close - c2_open);
      double c2_range = iHigh(m_symbol,  m_tf, startShift + 1) - iLow(m_symbol, m_tf, startShift + 1);

      bool strongBull = (c2_close > c2_open && c2_body > c2_range * 0.70 && (atr == 0 || c2_body >= atr * 0.6));
      bool strongBear = (c2_close < c2_open && c2_body > c2_range * 0.70 && (atr == 0 || c2_body >= atr * 0.6));

      double h3 = iHigh(m_symbol, m_tf, startShift + 2);
      double l1 = iLow(m_symbol,  m_tf, startShift);
      double l3 = iLow(m_symbol,  m_tf, startShift + 2);
      double h1 = iHigh(m_symbol, m_tf, startShift);

      if(strongBull && l1 > h3)
      {
         FVGZone fvg;
         fvg.bottom   = h3;
         fvg.top      = l1;
         fvg.midpoint = (fvg.top + fvg.bottom) / 2.0;
         fvg.time     = iTime(m_symbol, m_tf, startShift + 2);
         fvg.type     = FVG_BULL;
         fvg.filled   = false;
         fvg.rectName = m_objCounter++;
         AddFVG(fvg, visible);
      }

      if(strongBear && h1 < l3)
      {
         FVGZone fvg;
         fvg.top      = l3;
         fvg.bottom   = h1;
         fvg.midpoint = (fvg.top + fvg.bottom) / 2.0;
         fvg.time     = iTime(m_symbol, m_tf, startShift + 2);
         fvg.type     = FVG_BEAR;
         fvg.filled   = false;
         fvg.rectName = m_objCounter++;
         AddFVG(fvg, visible);
      }

      // Mark filled if price has traded through midpoint
      double curPrice = iClose(m_symbol, m_tf, startShift);
      for(int i = 0; i < m_count; i++)
      {
         if(m_fvgs[i].filled) continue;
         if(m_fvgs[i].type == FVG_BULL && curPrice < m_fvgs[i].bottom)
            { m_fvgs[i].filled = true; ExtendOrDeleteRect(i, startShift); }
         else if(m_fvgs[i].type == FVG_BEAR && curPrice > m_fvgs[i].top)
            { m_fvgs[i].filled = true; ExtendOrDeleteRect(i, startShift); }
         else
            ExtendOrDeleteRect(i, startShift);
      }
   }

   // Returns nearest unfilled FVG entry (midpoint) matching direction, 0 if none
   double NearestEntry(ENUM_FVG_TYPE direction, datetime afterTime = 0)
   {
      double best  = 0;
      double price = iClose(m_symbol, m_tf, 1);
      double dist  = DBL_MAX;

      for(int i = 0; i < m_count; i++)
      {
         if(m_fvgs[i].filled || m_fvgs[i].type != direction || m_fvgs[i].time < afterTime) continue;
         double d = MathAbs(m_fvgs[i].midpoint - price);
         if(d < dist) { dist = d; best = m_fvgs[i].midpoint; }
      }
      return best;
   }

   bool HasActiveFVG(ENUM_FVG_TYPE direction, datetime afterTime = 0)
   {
      for(int i = 0; i < m_count; i++)
         if(!m_fvgs[i].filled && m_fvgs[i].type == direction && m_fvgs[i].time >= afterTime) return true;
      return false;
   }
};
#endif
