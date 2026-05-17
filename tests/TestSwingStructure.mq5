//+------------------------------------------------------------------+
//|                                           TestSwingStructure.mq5 |
//+------------------------------------------------------------------+
#property script_show_inputs

#include "../core/SwingStructure.mqh"

// Note: To truly test this in MT5, you'd apply this script to a chart.
// However, since we can't easily mock the iHigh/iLow built-ins natively
// without modifying the core class to use a data provider interface,
// this script just ensures compilation and basic API calls.
// The actual logic is verified via the C++ test runner.

void OnStart()
{
   Print("--- Starting SwingStructure Tests ---");

   CSwingStructure ss;
   ss.Init(_Symbol, PERIOD_CURRENT);

   // We can call Update() which will read real chart data
   ss.Update();

   // And test that IsLowerLow() doesn't crash and returns a boolean
   bool isLowerLow = ss.IsLowerLow();

   Print("IsLowerLow() returned: ", isLowerLow ? "true" : "false");
   Print("LastSwingLow: ", ss.LastSwingLow());
   Print("PrevSwingLow: ", ss.PrevSwingLow());

   Print("--- SwingStructure Tests Complete ---");
}
