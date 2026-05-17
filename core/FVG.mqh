//+------------------------------------------------------------------+
//| FVG.mqh — Fair Value Gap detection + chart drawing              |
//+------------------------------------------------------------------+
#pragma once

#define MAX_FVGS 20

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

   void DrawRect(int idx)
   {
      if(!m_drawObjects) return;
      string name = ObjName(idx);
      color  clr  = (m_fvgs[idx].type == FVG_BULL) ? clrDodgerBlue : clrOrangeRed;
      datetime t2 = m_fvgs[idx].time + PeriodSeconds(m_tf) * 20;
      ObjectCreate(0, name, OBJ_RECTANGLE, 0,
                   m_fvgs[idx].time, m_fvgs[idx].top,
                   t2,               m_fvgs[idx].bottom);
      ObjectSetInteger(0, name, OBJPROP_COLOR,   clr);
      ObjectSetInteger(0, name, OBJPROP_STYLE,   STYLE_DOT);
      ObjectSetInteger(0, name, OBJPROP_WIDTH,   1);
      ObjectSetInteger(0, name, OBJPROP_FILL,    true);
      ObjectSetInteger(0, name, OBJPROP_BACK,    true);
      ObjectSetDouble(0,  name, OBJPROP_PRICE,   m_fvgs[idx].top);
   }

   void ExtendOrDeleteRect(int idx)
   {
      if(!m_drawObjects) return;
      string name = ObjName(idx);
      if(m_fvgs[idx].filled)
         ObjectDelete(0, name);
      else
      {
         datetime t2 = iTime(m_symbol, m_tf, 0) + PeriodSeconds(m_tf) * 20;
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

   void Update()
   {
      // Scan bar[1] as the displacement candle (confirmed bar)
      // Bullish FVG: gap between candle[2].high and candle[0].low, candle[1] strong bull
      // Bearish FVG: gap between candle[2].low  and candle[0].high, candle[1] strong bear

      double c1_open  = iOpen(m_symbol,  m_tf, 1);
      double c1_close = iClose(m_symbol, m_tf, 1);
      double c1_body  = MathAbs(c1_close - c1_open);
      double c1_range = iHigh(m_symbol,  m_tf, 1) - iLow(m_symbol, m_tf, 1);

      bool strongBull = (c1_close > c1_open && c1_body > c1_range * 0.6);
      bool strongBear = (c1_close < c1_open && c1_body > c1_range * 0.6);

      double h2 = iHigh(m_symbol, m_tf, 2);
      double l0 = iLow(m_symbol,  m_tf, 0);
      double l2 = iLow(m_symbol,  m_tf, 2);
      double h0 = iHigh(m_symbol, m_tf, 0);

      if(strongBull && l0 > h2)
      {
         FVGZone fvg;
         fvg.bottom   = h2;
         fvg.top      = l0;
         fvg.midpoint = (fvg.top + fvg.bottom) / 2.0;
         fvg.time     = iTime(m_symbol, m_tf, 2);
         fvg.type     = FVG_BULL;
         fvg.filled   = false;
         fvg.rectName = m_objCounter++;

         if(m_count < MAX_FVGS)
         {
            m_fvgs[m_count] = fvg;
            DrawRect(m_count);
            m_count++;
         }
      }

      if(strongBear && h0 < l2)
      {
         FVGZone fvg;
         fvg.top      = l2;
         fvg.bottom   = h0;
         fvg.midpoint = (fvg.top + fvg.bottom) / 2.0;
         fvg.time     = iTime(m_symbol, m_tf, 2);
         fvg.type     = FVG_BEAR;
         fvg.filled   = false;
         fvg.rectName = m_objCounter++;

         if(m_count < MAX_FVGS)
         {
            m_fvgs[m_count] = fvg;
            DrawRect(m_count);
            m_count++;
         }
      }

      // Mark filled if price has traded through midpoint
      double curPrice = iClose(m_symbol, m_tf, 1);
      for(int i = 0; i < m_count; i++)
      {
         if(m_fvgs[i].filled) continue;
         if(m_fvgs[i].type == FVG_BULL && curPrice < m_fvgs[i].bottom)
            { m_fvgs[i].filled = true; ExtendOrDeleteRect(i); }
         else if(m_fvgs[i].type == FVG_BEAR && curPrice > m_fvgs[i].top)
            { m_fvgs[i].filled = true; ExtendOrDeleteRect(i); }
         else
            ExtendOrDeleteRect(i);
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

   int Count() { return m_count; }
   FVGZone GetFVG(int idx) { return m_fvgs[idx]; }
};
