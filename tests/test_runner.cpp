#include <iostream>
#include <string>
#include <algorithm>

// MQL5 Type Mocks
#define string std::string
#define color int
#define datetime long
#define ENUM_TIMEFRAMES int

// MQL5 Constants Mocks
#define clrGold 1
#define clrMediumOrchid 2
#define OBJ_RECTANGLE 1
#define OBJPROP_COLOR 1
#define OBJPROP_FILL 2
#define OBJPROP_BACK 3
#define OBJPROP_WIDTH 4
#define SYMBOL_POINT 1
#define _Symbol "EURUSD"
#define PERIOD_CURRENT 0

// Math and String Mocks
double MathMax(double a, double b) { return std::max(a, b); }
double MathMin(double a, double b) { return std::min(a, b); }
string IntegerToString(int a) { return std::to_string(a); }

// API Mocks
double iOpen(string sym, int tf, int idx) { return 1.0; }
double iClose(string sym, int tf, int idx) { return 1.0; }
double iHigh(string sym, int tf, int idx) { return 1.0; }
double iLow(string sym, int tf, int idx) { return 1.0; }
long iTime(string sym, int tf, int idx) { return 1000; }
double SymbolInfoDouble(string sym, int prop) { return 0.0001; }
int PeriodSeconds(int tf) { return 60; }
void ObjectCreate(int chart_id, string name, int type, int sub_window, long time1, double price1, long time2, double price2) {}
void ObjectSetInteger(int chart_id, string name, int prop_id, long prop_value) {}

// Output mock
template<typename... Args>
void Print(Args... args) {
    int dummy[] = { 0, ( (void)(std::cout << args), 0 ) ... };
    std::cout << std::endl;
}

#define TEST_ENV

#include "../core/BreakerBlock.mqh"
#include "TestBreakerBlock.mq5"

int main() {
    RunTests();
    return failed_tests > 0 ? 1 : 0;
}
