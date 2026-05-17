//+------------------------------------------------------------------+
//| Test_MSS.mq5 — Tests for Market Structure Shift                 |
//+------------------------------------------------------------------+

// --- Test Doubles ---
#include "mock_mt5.h"

#define iClose Mock_iClose
#define iTime Mock_iTime

double g_mockClose = 0.0;
datetime g_mockTime = 0;

double Mock_iClose(string symbol, ENUM_TIMEFRAMES tf, int index)
{
   return g_mockClose;
}

datetime Mock_iTime(string symbol, ENUM_TIMEFRAMES tf, int index)
{
   return g_mockTime;
}

#include "../core/MSS.mqh"
#include "../core/SwingStructure.mqh"

class MockSwingStructure : public CSwingStructure
{
public:
   double m_mockSwingLow;
   double m_mockSwingHigh;

   MockSwingStructure() : m_mockSwingLow(0), m_mockSwingHigh(0) {}

   virtual double LastSwingLow() override
   {
      return m_mockSwingLow;
   }

   virtual double LastSwingHigh() override
   {
      return m_mockSwingHigh;
   }
};

// --- Test Cases ---

void Test_ArmBearishMSS_ValidLow()
{
   Print("Running Test_ArmBearishMSS_ValidLow...");

   MockSwingStructure mockSwing;
   mockSwing.m_mockSwingLow = 1.1000;

   CMSS mss;
   mss.Init("EURUSD", PERIOD_M15, &mockSwing);

   double sweepHigh = 1.1100;
   datetime sweepTime = 123456789;

   // Arm the bearish MSS
   mss.ArmBearishMSS(sweepHigh, sweepTime);

   // Verify initial state
   if(mss.GetSweepHigh() != sweepHigh) { Print("FAIL: GetSweepHigh mismatch"); return; }
   if(mss.GetBearSweepTime() != sweepTime) { Print("FAIL: GetBearSweepTime mismatch"); return; }
   if(mss.IsBearMSSConfirmed()) { Print("FAIL: Should not be confirmed initially"); return; }

   // Simulate price dropping below swing low
   g_mockClose = 1.0900;
   mss.Update();

   if(!mss.IsBearMSSConfirmed()) { Print("FAIL: Should be confirmed after price drop"); return; }

   Print("PASS: Test_ArmBearishMSS_ValidLow");
}

void Test_ArmBearishMSS_ZeroLow()
{
   Print("Running Test_ArmBearishMSS_ZeroLow...");

   MockSwingStructure mockSwing;
   mockSwing.m_mockSwingLow = 0.0; // No valid swing low

   CMSS mss;
   mss.Init("EURUSD", PERIOD_M15, &mockSwing);

   double sweepHigh = 1.1100;
   datetime sweepTime = 123456789;

   // Arm the bearish MSS
   mss.ArmBearishMSS(sweepHigh, sweepTime);

   // Verify initial state
   if(mss.GetSweepHigh() != sweepHigh) { Print("FAIL: GetSweepHigh mismatch"); return; }
   if(mss.GetBearSweepTime() != sweepTime) { Print("FAIL: GetBearSweepTime mismatch"); return; }
   if(mss.IsBearMSSConfirmed()) { Print("FAIL: Should not be confirmed initially"); return; }

   // Simulate price dropping below a theoretical low
   g_mockClose = 1.0900;
   mss.Update();

   // Should still not be confirmed because pending was false
   if(mss.IsBearMSSConfirmed()) { Print("FAIL: Should not be confirmed if no valid swing low existed"); return; }

   Print("PASS: Test_ArmBearishMSS_ZeroLow");
}

// --- Runner ---
void OnStart()
{
   Test_ArmBearishMSS_ValidLow();
   Test_ArmBearishMSS_ZeroLow();
}

#ifdef __cplusplus
int main()
{
   OnStart();
   return 0;
}
#endif
