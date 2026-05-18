//+------------------------------------------------------------------+
//| RunTests.mq5 — Script to run all test suites                     |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property link      "https://example.com"
#property version   "1.00"
#property script_show_inputs

#include "TestMSS.mqh"

//+------------------------------------------------------------------+
//| Script program start function                                    |
//+------------------------------------------------------------------+
void OnStart()
{
   Print("--- Starting Tests ---");

   bool success = true;

   success &= CTestMSS::RunAllTests();

   if (success)
      Print("--- All Tests Completed Successfully ---");
   else
      Print("--- Some Tests Failed ---");
}
