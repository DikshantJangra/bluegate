//+------------------------------------------------------------------+
//| TestSwingStructure.mq5                                           |
//+------------------------------------------------------------------+
#property strict

#include "../core/SwingStructure.mqh"

// Subclass to expose mock injection
class CSwingStructureTest : public CSwingStructure
{
public:
   void AddMockSwing(double price, bool isHigh)
   {
      SwingPoint sp;
      sp.price = price;
      sp.isHigh = isHigh;
      sp.time = 0; // Mock time

      ShiftAndInsert(sp);
   }

   void Clear()
   {
      m_count = 0;
   }
};

// Simple assert
void Assert(bool condition, string message)
{
   if(!condition)
   {
      Print("FAIL: ", message);
   }
   else
   {
      Print("PASS: ", message);
   }
}

// Tests
void TestHigherHigh_HappyPath()
{
   CSwingStructureTest swing;
   swing.Init("EURUSD", PERIOD_H1);

   swing.AddMockSwing(1.1000, true); // Prev High
   swing.AddMockSwing(1.0500, false); // Low
   swing.AddMockSwing(1.2000, true); // Last High

   Assert(swing.IsHigherHigh() == true, "TestHigherHigh_HappyPath - Last > Prev");
}

void TestHigherHigh_LowerHigh()
{
   CSwingStructureTest swing;
   swing.Init("EURUSD", PERIOD_H1);

   swing.AddMockSwing(1.2000, true); // Prev High
   swing.AddMockSwing(1.0500, false); // Low
   swing.AddMockSwing(1.1000, true); // Last High

   Assert(swing.IsHigherHigh() == false, "TestHigherHigh_LowerHigh - Last < Prev");
}

void TestHigherHigh_EqualHigh()
{
   CSwingStructureTest swing;
   swing.Init("EURUSD", PERIOD_H1);

   swing.AddMockSwing(1.2000, true); // Prev High
   swing.AddMockSwing(1.0500, false); // Low
   swing.AddMockSwing(1.2000, true); // Last High

   Assert(swing.IsHigherHigh() == false, "TestHigherHigh_EqualHigh - Last == Prev");
}

void TestHigherHigh_NotEnoughSwings()
{
   CSwingStructureTest swing;
   swing.Init("EURUSD", PERIOD_H1);

   swing.AddMockSwing(1.2000, true); // Last High (only one)

   Assert(swing.IsHigherHigh() == false, "TestHigherHigh_NotEnoughSwings - Only 1 high");
}

void TestHigherHigh_NoSwings()
{
   CSwingStructureTest swing;
   swing.Init("EURUSD", PERIOD_H1);

   Assert(swing.IsHigherHigh() == false, "TestHigherHigh_NoSwings - Empty structure");
}

void TestHigherHigh_OnlyLows()
{
   CSwingStructureTest swing;
   swing.Init("EURUSD", PERIOD_H1);

   swing.AddMockSwing(1.0500, false); // Low
   swing.AddMockSwing(1.0600, false); // Low

   Assert(swing.IsHigherHigh() == false, "TestHigherHigh_OnlyLows - No highs");
}

void OnStart()
{
   Print("Running SwingStructure Tests");
   TestHigherHigh_HappyPath();
   TestHigherHigh_LowerHigh();
   TestHigherHigh_EqualHigh();
   TestHigherHigh_NotEnoughSwings();
   TestHigherHigh_NoSwings();
   TestHigherHigh_OnlyLows();
   Print("Done");
}
