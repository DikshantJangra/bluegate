//+------------------------------------------------------------------+
//| run_tests.mq5                                                    |
//| Script to run LiquiditySweep unit tests                          |
//+------------------------------------------------------------------+
#property script_show_inputs

#include "TestLiquiditySweep.mqh"

void OnStart()
{
   Print("--- Starting LiquiditySweep Unit Tests ---");

   bool success = CLiquiditySweepTests::RunAllTests();

   if(success)
      Print("--- All Tests Completed Successfully ---");
   else
      Print("--- Some Tests Failed ---");
}
