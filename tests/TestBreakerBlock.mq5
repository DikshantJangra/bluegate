//+------------------------------------------------------------------+
//|                                             TestBreakerBlock.mq5 |
//+------------------------------------------------------------------+
#ifndef TEST_ENV
#property script_show_inputs
#include "../core/BreakerBlock.mqh"
#endif

int failed_tests = 0;

void AssertEqual(int expected, int actual, string testName)
{
   if(expected == actual)
   {
      Print("[PASS] ", testName);
   }
   else
   {
      Print("[FAIL] ", testName, " - Expected: ", expected, " Actual: ", actual);
      failed_tests++;
   }
}

void RunTests()
{
   Print("Running TestBreakerBlock...");

   CBreakerBlock bb;
   bb.Init(_Symbol, PERIOD_CURRENT, false);

   // Test 1: Initially count is 0
   AssertEqual(0, bb.Count(), "Initial count is 0");

   // Test 2: Register one bearish OB
   bb.RegisterBearishOB(1);
   AssertEqual(1, bb.Count(), "Count is 1 after one registration");

   // Test 3: Register up to MAX_BREAKERS
   for(int i = 1; i < MAX_BREAKERS; i++)
   {
      bb.RegisterBearishOB(1);
   }
   AssertEqual(MAX_BREAKERS, bb.Count(), "Count equals MAX_BREAKERS after reaching limit");

   // Test 4: Exceeding MAX_BREAKERS
   bb.RegisterBearishOB(1);
   AssertEqual(MAX_BREAKERS, bb.Count(), "Count does not exceed MAX_BREAKERS");

   Print("TestBreakerBlock completed.");
}

void OnStart()
{
   RunTests();
}
