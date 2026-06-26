//+------------------------------------------------------------------+
//| BreakerBlock.mqh — Former OB broken through, now acting as S/R  |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_BREAKER_BLOCK_MQH
#define BLUEGATE_BREAKER_BLOCK_MQH

#define MAX_BREAKERS 10

enum ENUM_BB_TYPE { BB_NONE, BB_BULL, BB_BEAR };

struct BreakerZone
{
   double       open;
   double       close;
   double       high;
   double       low;
   datetime     time;
   ENUM_BB_TYPE type;
   bool         triggered;   // price swept beyond, closed back inside
   bool         used;
};

class CBreakerBlock
{
protected:
   BreakerZone m_breakers[MAX_BREAKERS];
   int         m_count;
   string      m_symbol;
   ENUM_TIMEFRAMES m_tf;
   bool        m_drawObjects;
   int         m_objCounter;

   string ObjName(int id, bool isSL)
   {
      return "BG_BB_" + IntegerToString(id) + (isSL ? "_SL" : "_E");
   }

   void DrawZone(int idx, bool visible = true)
   {
      if(!m_drawObjects) return;
      string name = ObjName(idx, false);
      color  clr  = (m_breakers[idx].type == BB_BULL) ? 0x003C50 : 0x461E32;
      datetime t2 = m_breakers[idx].time + PeriodSeconds(m_tf) * 30;
      double top  = MathMax(m_breakers[idx].open, m_breakers[idx].close);
      double bot  = MathMin(m_breakers[idx].open, m_breakers[idx].close);

      ObjectCreate(0, name, OBJ_RECTANGLE, 0, m_breakers[idx].time, top, t2, bot);
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      ObjectSetInteger(0, name, OBJPROP_FILL,  true);
      ObjectSetInteger(0, name, OBJPROP_BACK,  true);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
   }

public:
   CBreakerBlock() : m_count(0), m_drawObjects(true), m_objCounter(0) {}

   void Init(string symbol, ENUM_TIMEFRAMES tf, bool draw = true)
   {
      m_symbol      = symbol;
      m_tf          = tf;
      m_drawObjects = draw;
      m_count       = 0;
   }

   int GetCount() const { return m_count; }
   bool GetBreaker(int idx, BreakerZone &breaker) const
   {
      if(idx >= 0 && idx < m_count)
      {
         breaker = m_breakers[idx];
         return true;
      }
      return false;
   }

   // Add a zone with dedup-by-candle-time and oldest-out eviction when full.
   // Without this the registry saturates at MAX_BREAKERS with stale blocks and
   // never admits a fresh OB, silently freezing the Breaker signal path.
   void AddBreaker(BreakerZone &bz)
   {
      for(int i = 0; i < m_count; i++)
         if(m_breakers[i].time == bz.time && m_breakers[i].type == bz.type) return; // already tracked

      if(m_count < MAX_BREAKERS)
         m_breakers[m_count++] = bz;
      else
      {
         for(int i = 0; i < MAX_BREAKERS - 1; i++)
            m_breakers[i] = m_breakers[i+1];
         m_breakers[MAX_BREAKERS-1] = bz;
      }
   }

   // Register a bearish OB candle (potential future bullish breaker)
   void RegisterBearishOB(int barIndex)
   {
      BreakerZone bz;
      bz.open    = iOpen(m_symbol,  m_tf, barIndex);
      bz.close   = iClose(m_symbol, m_tf, barIndex);
      bz.high    = iHigh(m_symbol,  m_tf, barIndex);
      bz.low     = iLow(m_symbol,   m_tf, barIndex);
      bz.time    = iTime(m_symbol,  m_tf, barIndex);
      bz.type    = BB_BULL;   // will become bullish breaker if price returns
      bz.triggered = false;
      bz.used      = false;
      AddBreaker(bz);
   }

   void RegisterBullishOB(int barIndex)
   {
      BreakerZone bz;
      bz.open    = iOpen(m_symbol,  m_tf, barIndex);
      bz.close   = iClose(m_symbol, m_tf, barIndex);
      bz.high    = iHigh(m_symbol,  m_tf, barIndex);
      bz.low     = iLow(m_symbol,   m_tf, barIndex);
      bz.time    = iTime(m_symbol,  m_tf, barIndex);
      bz.type    = BB_BEAR;  // will become bearish breaker if price returns
      bz.triggered = false;
      bz.used      = false;
      AddBreaker(bz);
   }

   void Update(bool visible = true, int startShift = 1)
   {
      double high  = iHigh(m_symbol,  m_tf, startShift);
      double low   = iLow(m_symbol,   m_tf, startShift);
      double close = iClose(m_symbol, m_tf, startShift);

      for(int i = 0; i < m_count; i++)
      {
         if(m_breakers[i].used) continue;

         double top = MathMax(m_breakers[i].open, m_breakers[i].close);
         double bot = MathMin(m_breakers[i].open, m_breakers[i].close);

         if(m_breakers[i].type == BB_BULL)
         {
            // Bullish breaker: price wicks below block then closes back inside
            if(!m_breakers[i].triggered)
            {
               if(low < bot && close >= bot && close <= top)
               {
                  m_breakers[i].triggered = true;
                  DrawZone(i, visible);
               }
            }
         }
         else // BB_BEAR
         {
            // Bearish breaker: price wicks above block then closes back inside
            if(!m_breakers[i].triggered)
            {
               if(high > top && close <= top && close >= bot)
               {
                  m_breakers[i].triggered = true;
                  DrawZone(i, visible);
               }
            }
         }
      }
   }

   // Returns true if a bullish breaker just triggered on bar[1]
   bool BullishBreakerTriggered(double &entryPrice, double &slPrice)
   {
      for(int i = 0; i < m_count; i++)
      {
         if(m_breakers[i].type == BB_BULL && m_breakers[i].triggered && !m_breakers[i].used)
         {
            entryPrice           = MathMax(m_breakers[i].open, m_breakers[i].close);
            slPrice              = m_breakers[i].low - 2 * SymbolInfoDouble(m_symbol, SYMBOL_POINT);
            m_breakers[i].used   = true;
            return true;
         }
      }
      return false;
   }

   bool BearishBreakerTriggered(double &entryPrice, double &slPrice)
   {
      for(int i = 0; i < m_count; i++)
      {
         if(m_breakers[i].type == BB_BEAR && m_breakers[i].triggered && !m_breakers[i].used)
         {
            entryPrice           = MathMin(m_breakers[i].open, m_breakers[i].close);
            slPrice              = m_breakers[i].high + 2 * SymbolInfoDouble(m_symbol, SYMBOL_POINT);
            m_breakers[i].used   = true;
            return true;
         }
      }
      return false;
   }
};
#endif
