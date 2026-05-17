//+------------------------------------------------------------------+
//| TestMSS.mq5 — Unit Tests for MSS module                          |
//+------------------------------------------------------------------+
#property script_show_inputs

#include "TestFramework.mqh"
#include "../core/MSS.mqh"
#include "../core/SwingStructure.mqh"

void OnStart()
{
   Print("Running tests for CMSS...");

   Test_MSS_Init();

   PrintTestResults();
}

void Test_MSS_Init()
{
   CMSS mss;
   CSwingStructure swing;

   string testSymbol = "EURUSD";
   ENUM_TIMEFRAMES testTF = PERIOD_H1;

   mss.Init(testSymbol, testTF, GetPointer(swing));

   AssertEqualString(testSymbol, mss.GetSymbol(), "MSS Init - Symbol matches");
   AssertEqualInt(testTF, mss.GetTimeframe(), "MSS Init - Timeframe matches");
   AssertTrue(mss.GetSwing() == GetPointer(swing), "MSS Init - Swing Structure pointer matches");
}
