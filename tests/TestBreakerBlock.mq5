//+------------------------------------------------------------------+
//|                                             TestBreakerBlock.mq5 |
//|                                                       BLUEGATE AI|
//+------------------------------------------------------------------+
#property strict

#include "../core/BreakerBlock.mqh"

//+------------------------------------------------------------------+
//| Test Class derived from CBreakerBlock to inject state            |
//+------------------------------------------------------------------+
class CBreakerBlockTest : public CBreakerBlock
{
public:
   CBreakerBlockTest() {}

   void SetupTestState(int index, ENUM_BB_TYPE type, bool triggered, bool used, double open, double close, double low)
   {
      if (index >= 0 && index < MAX_BREAKERS)
      {
         m_breakers[index].type = type;
         m_breakers[index].triggered = triggered;
         m_breakers[index].used = used;
         m_breakers[index].open = open;
         m_breakers[index].close = close;
         m_breakers[index].low = low;
         if (index >= m_count) m_count = index + 1;
      }
   }

   void ResetCount()
   {
      m_count = 0;
   }

   void SetSymbol(string symbol)
   {
      m_symbol = symbol;
   }
};

//+------------------------------------------------------------------+
//| Assert Function                                                  |
//+------------------------------------------------------------------+
void AssertTrue(bool condition, string testName)
{
   if (condition)
      Print("[PASS] ", testName);
   else
      Print("[FAIL] ", testName);
}

void AssertFalse(bool condition, string testName)
{
   if (!condition)
      Print("[PASS] ", testName);
   else
      Print("[FAIL] ", testName);
}

void AssertEqualDouble(double expected, double actual, string testName)
{
   if (MathAbs(expected - actual) < 0.00001)
      Print("[PASS] ", testName);
   else
      Print("[FAIL] ", testName, " - Expected: ", expected, " Actual: ", actual);
}

//+------------------------------------------------------------------+
//| Test Suites                                                      |
//+------------------------------------------------------------------+
void Test_BullishBreakerTriggered()
{
   CBreakerBlockTest bb;
   bb.Init("EURUSD", PERIOD_H1, false);
   bb.SetSymbol("EURUSD"); // Ensure symbol is set for SymbolInfoDouble

   double entryPrice = 0.0;
   double slPrice = 0.0;

   // Test 1: Empty breakers list
   bb.ResetCount();
   AssertFalse(bb.BullishBreakerTriggered(entryPrice, slPrice), "Test 1: Empty breakers list returns false");

   // Test 2: Breaker exists but not triggered
   bb.ResetCount();
   bb.SetupTestState(0, BB_BULL, false, false, 1.1000, 1.1050, 1.0900);
   AssertFalse(bb.BullishBreakerTriggered(entryPrice, slPrice), "Test 2: Untriggered breaker returns false");

   // Test 3: Breaker is triggered but already used
   bb.ResetCount();
   bb.SetupTestState(0, BB_BULL, true, true, 1.1000, 1.1050, 1.0900);
   AssertFalse(bb.BullishBreakerTriggered(entryPrice, slPrice), "Test 3: Used breaker returns false");

   // Test 4: Breaker is of type BB_BEAR
   bb.ResetCount();
   bb.SetupTestState(0, BB_BEAR, true, false, 1.1000, 1.1050, 1.0900);
   AssertFalse(bb.BullishBreakerTriggered(entryPrice, slPrice), "Test 4: Bearish breaker returns false for bullish trigger");

   // Test 5: Happy path - BB_BULL, triggered, not used
   bb.ResetCount();
   bb.SetupTestState(0, BB_BULL, true, false, 1.1000, 1.1050, 1.0900);

   bool result = bb.BullishBreakerTriggered(entryPrice, slPrice);
   AssertTrue(result, "Test 5: Valid bullish breaker returns true");
   AssertEqualDouble(1.1050, entryPrice, "Test 5: Entry price is max of open/close");

   // SL is calculated using SymbolInfoDouble("EURUSD", SYMBOL_POINT).
   // Since we are in a test script, this might return 0 depending on the environment,
   // or a real value if running on a chart. We will just check if slPrice is correctly set.
   // slPrice = m_breakers[i].low - 2 * SymbolInfoDouble(m_symbol, SYMBOL_POINT);
   double point = SymbolInfoDouble("EURUSD", SYMBOL_POINT);
   AssertEqualDouble(1.0900 - 2 * point, slPrice, "Test 5: SL price correctly calculated");
}

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   Print("Starting BreakerBlock Tests...");

   Test_BullishBreakerTriggered();

   Print("Tests Completed.");
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
}
