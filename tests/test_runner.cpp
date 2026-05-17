#include <iostream>
#include <string>
#include <vector>

using namespace std;

// MQL5 Type Mocks
typedef long long datetime;
typedef string string_mql; // to avoid conflict with std::string

enum ENUM_TIMEFRAMES { PERIOD_H1 = 16385 };
enum ENUM_ORDER_TYPE { ORDER_TYPE_BUY = 0, ORDER_TYPE_SELL = 1 };

// MQL5 Environment Mocks
double iHigh(string symbol, int tf, int shift) { return 0.0; }
double iLow(string symbol, int tf, int shift) { return 0.0; }
double iClose(string symbol, int tf, int shift) { return 0.0; }
datetime iTime(string symbol, int tf, int shift) { return 0; }
void Print(string message) { cout << message << endl; }
void Print(string m1, string m2) { cout << m1 << m2 << endl; }

// Include the target file
// Need to pre-define #pragma once
#define once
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
int tests_failed = 0;
void Assert(bool condition, string message)
{
   if(!condition)
   {
      Print("FAIL: ", message);
      tests_failed++;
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

int main()
{
   Print("Running SwingStructure Tests");
   TestHigherHigh_HappyPath();
   TestHigherHigh_LowerHigh();
   TestHigherHigh_EqualHigh();
   TestHigherHigh_NotEnoughSwings();
   TestHigherHigh_NoSwings();
   TestHigherHigh_OnlyLows();
   Print("Done");

   return tests_failed > 0 ? 1 : 0;
}