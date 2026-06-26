//+------------------------------------------------------------------+
//| SwingStructure.mqh — 3-bar pivot swing detection                 |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_SWING_STRUCTURE_MQH
#define BLUEGATE_SWING_STRUCTURE_MQH

#define MAX_SWINGS 5

struct SwingPoint
{
   double price;
   datetime time;
   bool    isHigh;
};

class CSwingStructure
{
protected:
   SwingPoint m_swings[MAX_SWINGS];
   int        m_count;
   int        m_head;
   string     m_symbol;
   ENUM_TIMEFRAMES m_tf;

   void ShiftAndInsert(SwingPoint &sp)
   {
      m_head = (m_head == 0) ? (MAX_SWINGS - 1) : (m_head - 1);
      m_swings[m_head] = sp;
      if(m_count < MAX_SWINGS) m_count++;
   }

public:
   CSwingStructure() : m_count(0), m_head(0) {}

   void Init(string symbol, ENUM_TIMEFRAMES tf)
   {
      m_symbol = symbol;
      m_tf     = tf;
      m_count  = 0;
      m_head   = 0;
   }

   void Update(int startShift = 1)
   {
      // 3-bar pivot: bar[startShift + 1] must be highest/lowest of bar[startShift], bar[startShift + 1], bar[startShift + 2]
      // Reliable on H1 — quality gate is applied downstream via MSS/FVG filters
      double h1 = iHigh(m_symbol, m_tf, startShift);
      double h2 = iHigh(m_symbol, m_tf, startShift + 1);
      double h3 = iHigh(m_symbol, m_tf, startShift + 2);

      double l1 = iLow(m_symbol, m_tf, startShift);
      double l2 = iLow(m_symbol, m_tf, startShift + 1);
      double l3 = iLow(m_symbol, m_tf, startShift + 2);

      // Swing High: bar[startShift + 1] is highest of bars startShift to startShift + 2
      if(h2 > h1 && h2 > h3)
      {
         SwingPoint sp;
         sp.price  = h2;
         sp.time   = iTime(m_symbol, m_tf, startShift + 1);
         sp.isHigh = true;
         if(m_count == 0 || m_swings[m_head].price != sp.price)
            ShiftAndInsert(sp);
      }

      // Swing Low: bar[startShift + 1] is lowest of bars startShift to startShift + 2
      if(l2 < l1 && l2 < l3)
      {
         SwingPoint sp;
         sp.price  = l2;
         sp.time   = iTime(m_symbol, m_tf, startShift + 1);
         sp.isHigh = false;
         if(m_count == 0 || m_swings[m_head].price != sp.price)
            ShiftAndInsert(sp);
      }
   }

   // Last confirmed swing high price (returns 0 if none)
   double LastSwingHigh()
   {
      for(int i = 0; i < m_count; i++)
         if(GetSwing(i).isHigh) return GetSwing(i).price;
      return 0;
   }

   // Last confirmed swing low price (returns 0 if none)
   double LastSwingLow()
   {
      for(int i = 0; i < m_count; i++)
         if(!GetSwing(i).isHigh) return GetSwing(i).price;
      return 0;
   }

   // Second-last swing high (for HH/LH checks)
   double PrevSwingHigh()
   {
      int found = 0;
      for(int i = 0; i < m_count; i++)
         if(GetSwing(i).isHigh) { found++; if(found == 2) return GetSwing(i).price; }
      return 0;
   }

   double PrevSwingLow()
   {
      int found = 0;
      for(int i = 0; i < m_count; i++)
         if(!GetSwing(i).isHigh) { found++; if(found == 2) return GetSwing(i).price; }
      return 0;
   }

   bool IsHigherHigh()
   {
      double last = LastSwingHigh();
      double prev = PrevSwingHigh();
      return (last > 0 && prev > 0 && last > prev);
   }

   bool IsLowerLow()
   {
      double last = LastSwingLow();
      double prev = PrevSwingLow();
      return (last > 0 && prev > 0 && last < prev);
   }

   bool IsBreakOfStructure(ENUM_ORDER_TYPE direction)
   {
      double close1 = iClose(m_symbol, m_tf, 1);
      if(direction == ORDER_TYPE_BUY)
      {
         double sh = LastSwingHigh();
         return (sh > 0 && close1 > sh);
      }
      else
      {
         double sl = LastSwingLow();
         return (sl > 0 && close1 < sl);
      }
   }

   // Raw access for other modules
   int Count() { return m_count; }
   SwingPoint GetSwing(int idx)
   {
      int real_idx = m_head + idx;
      if (real_idx >= MAX_SWINGS) real_idx -= MAX_SWINGS;
      return m_swings[real_idx];
   }
};
#endif
