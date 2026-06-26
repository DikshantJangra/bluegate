//+------------------------------------------------------------------+
//| Test_MSS.mq5 — Tests for Market Structure Shift                 |
//+------------------------------------------------------------------+

#define iClose Mock_iClose

double g_mockClose = 0.0;

double Mock_iClose(string symbol, ENUM_TIMEFRAMES tf, int index)
{
   return g_mockClose;
}

#include "../core/MSS.mqh"

void Test_ArmBearishMSS_ValidLow()
{
   Print("Running Test_ArmBearishMSS_ValidLow...");

   CMSS mss;
   mss.Init("EURUSD", PERIOD_M15);

   double sweepHigh = 1.1100;
   datetime sweepTime = 123456789;
   double swingLow = 1.1000;

   // Arm the bearish MSS
   mss.ArmBearishMSS(sweepHigh, sweepTime, swingLow);

   // Verify initial state
   if(mss.GetSweepHigh() != sweepHigh) { Print("FAIL: GetSweepHigh mismatch"); return; }
   if(mss.GetBearSweepTime() != sweepTime) { Print("FAIL: GetBearSweepTime mismatch"); return; }
   if(mss.IsBearMSSConfirmed()) { Print("FAIL: Should not be confirmed initially"); return; }

   // Simulate price dropping below swing low
   g_mockClose = 1.0900;
   mss.Update(1.1500, swingLow);

   if(!mss.IsBearMSSConfirmed()) { Print("FAIL: Should be confirmed after price drop"); return; }

   Print("PASS: Test_ArmBearishMSS_ValidLow");
}

void Test_ArmBearishMSS_ZeroLow()
{
   Print("Running Test_ArmBearishMSS_ZeroLow...");

   CMSS mss;
   mss.Init("EURUSD", PERIOD_M15);

   double sweepHigh = 1.1100;
   datetime sweepTime = 123456789;
   double swingLow = 0.0; // No valid swing low

   // Arm the bearish MSS
   mss.ArmBearishMSS(sweepHigh, sweepTime, swingLow);

   // Verify initial state
   if(mss.GetSweepHigh() != sweepHigh) { Print("FAIL: GetSweepHigh mismatch"); return; }
   if(mss.GetBearSweepTime() != sweepTime) { Print("FAIL: GetBearSweepTime mismatch"); return; }
   if(mss.IsBearMSSConfirmed()) { Print("FAIL: Should not be confirmed initially"); return; }

   // Simulate price dropping below a theoretical low
   g_mockClose = 1.0900;
   mss.Update(1.1500, swingLow);

   // Should still not be confirmed because pending was false (swingLow was 0)
   if(mss.IsBearMSSConfirmed()) { Print("FAIL: Should not be confirmed if no valid swing low existed"); return; }

   Print("PASS: Test_ArmBearishMSS_ZeroLow");
}

// --- Runner ---
void OnStart()
{
   Test_ArmBearishMSS_ValidLow();
   Test_ArmBearishMSS_ZeroLow();
}
