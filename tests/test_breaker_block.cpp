#include <iostream>
#include <string>
#include <cmath>
#include <algorithm>
#include <vector>
#include <cassert>

// MQL5 Type Mocks
typedef std::string string;
typedef long long datetime;
typedef int color;
typedef int ENUM_TIMEFRAMES;

// MQL5 Constants
const color clrGold = 1;
const color clrMediumOrchid = 2;
const int OBJ_RECTANGLE = 1;
const int OBJPROP_COLOR = 1;
const int OBJPROP_FILL = 2;
const int OBJPROP_BACK = 3;
const int OBJPROP_WIDTH = 4;
const int OBJPROP_TIMEFRAMES = 10;
const int OBJ_ALL_PERIODS = 1;
const int OBJ_NO_PERIODS = 0;
const int SYMBOL_POINT = 1;

// MQL5 Math Functions
double MathMax(double a, double b) { return std::max(a, b); }
double MathMin(double a, double b) { return std::min(a, b); }

// MQL5 String Functions
string IntegerToString(int v) { return std::to_string(v); }

// Mock Data Storage
std::vector<double> mock_highs;
std::vector<double> mock_lows;
std::vector<double> mock_closes;
std::vector<double> mock_opens;
std::vector<datetime> mock_times;

void ResetMocks() {
    mock_highs.clear();
    mock_lows.clear();
    mock_closes.clear();
    mock_opens.clear();
    mock_times.clear();
}

void SetMockData(int size) {
    mock_highs.resize(size, 0.0);
    mock_lows.resize(size, 0.0);
    mock_closes.resize(size, 0.0);
    mock_opens.resize(size, 0.0);
    mock_times.resize(size, 0);
}

// MQL5 Functions
double iHigh(string symbol, ENUM_TIMEFRAMES tf, int index) {
    if (index >= 0 && index < mock_highs.size()) return mock_highs[index];
    return 0.0;
}

double iLow(string symbol, ENUM_TIMEFRAMES tf, int index) {
    if (index >= 0 && index < mock_lows.size()) return mock_lows[index];
    return 0.0;
}

double iClose(string symbol, ENUM_TIMEFRAMES tf, int index) {
    if (index >= 0 && index < mock_closes.size()) return mock_closes[index];
    return 0.0;
}

double iOpen(string symbol, ENUM_TIMEFRAMES tf, int index) {
    if (index >= 0 && index < mock_opens.size()) return mock_opens[index];
    return 0.0;
}

datetime iTime(string symbol, ENUM_TIMEFRAMES tf, int index) {
    if (index >= 0 && index < mock_times.size()) return mock_times[index];
    return 0;
}

double SymbolInfoDouble(string name, int prop_id) {
    return 0.00001; // 1 pip
}

int PeriodSeconds(ENUM_TIMEFRAMES tf) {
    return 60; // 1 min
}

void ObjectCreate(long chart_id, string name, int type, int window, datetime time1, double price1, datetime time2, double price2) {}
void ObjectSetInteger(long chart_id, string name, int prop_id, long prop_value) {}

// Include the header we want to test
#include "../core/BreakerBlock.mqh"

void TestBullishBreakerTrigger() {
    ResetMocks();
    SetMockData(5);

    CBreakerBlock breaker;
    breaker.Init("EURUSD", 0, false);

    // Create a bearish OB at bar 3. This registers a BB_BULL
    mock_opens[3] = 1.1020;
    mock_closes[3] = 1.1000;
    mock_highs[3] = 1.1030;
    mock_lows[3] = 1.0990;
    mock_times[3] = 1000;

    breaker.RegisterBearishOB(3);

    // We want to trigger it. Bullish Breaker: price wicks below block then closes back inside.
    // Block bot = 1.1000, top = 1.1020
    // Test bar is index 1.
    mock_highs[1] = 1.1010;
    mock_lows[1] = 1.0980; // Wicks below bot (1.1000)
    mock_closes[1] = 1.1005; // Closes back inside [1.1000, 1.1020]

    breaker.Update();

    double entry = 0, sl = 0;
    bool triggered = breaker.BullishBreakerTriggered(entry, sl);

    assert(triggered == true);
    assert(entry == 1.1020);
    assert(sl == 1.0990 - 2 * 0.00001);

    std::cout << "TestBullishBreakerTrigger passed!" << std::endl;
}

void TestBullishBreakerNoTrigger() {
    ResetMocks();
    SetMockData(5);

    CBreakerBlock breaker;
    breaker.Init("EURUSD", 0, false);

    mock_opens[3] = 1.1020;
    mock_closes[3] = 1.1000;
    mock_highs[3] = 1.1030;
    mock_lows[3] = 1.0990;
    mock_times[3] = 1000;

    breaker.RegisterBearishOB(3);

    // Negative test: does not wick below bot
    mock_highs[1] = 1.1010;
    mock_lows[1] = 1.1005; // No wick below bot (1.1000)
    mock_closes[1] = 1.1005;

    breaker.Update();

    double entry = 0, sl = 0;
    bool triggered = breaker.BullishBreakerTriggered(entry, sl);

    assert(triggered == false);

    // Negative test: wicks below, but closes outside (below)
    mock_highs[1] = 1.1010;
    mock_lows[1] = 1.0980; // Wicks below bot (1.1000)
    mock_closes[1] = 1.0995; // Closes below bot

    breaker.Update();
    triggered = breaker.BullishBreakerTriggered(entry, sl);
    assert(triggered == false);

    // Negative test: wicks below, but closes outside (above)
    mock_highs[1] = 1.1030;
    mock_lows[1] = 1.0980; // Wicks below bot (1.1000)
    mock_closes[1] = 1.1025; // Closes above top

    breaker.Update();
    triggered = breaker.BullishBreakerTriggered(entry, sl);
    assert(triggered == false);

    std::cout << "TestBullishBreakerNoTrigger passed!" << std::endl;
}

void TestBearishBreakerTrigger() {
    ResetMocks();
    SetMockData(5);

    CBreakerBlock breaker;
    breaker.Init("EURUSD", 0, false);

    // Create a bullish OB at bar 3. This registers a BB_BEAR
    mock_opens[3] = 1.1000;
    mock_closes[3] = 1.1020;
    mock_highs[3] = 1.1030;
    mock_lows[3] = 1.0990;
    mock_times[3] = 1000;

    breaker.RegisterBullishOB(3);

    // Bearish breaker: price wicks above block then closes back inside.
    // Block top = 1.1020, bot = 1.1000
    mock_highs[1] = 1.1040; // Wicks above top
    mock_lows[1] = 1.1010;
    mock_closes[1] = 1.1015; // Closes back inside [1.1000, 1.1020]

    breaker.Update();

    double entry = 0, sl = 0;
    bool triggered = breaker.BearishBreakerTriggered(entry, sl);

    assert(triggered == true);
    assert(entry == 1.1000);
    assert(sl == 1.1030 + 2 * 0.00001);

    std::cout << "TestBearishBreakerTrigger passed!" << std::endl;
}

void TestBearishBreakerNoTrigger() {
    ResetMocks();
    SetMockData(5);

    CBreakerBlock breaker;
    breaker.Init("EURUSD", 0, false);

    mock_opens[3] = 1.1000;
    mock_closes[3] = 1.1020;
    mock_highs[3] = 1.1030;
    mock_lows[3] = 1.0990;
    mock_times[3] = 1000;

    breaker.RegisterBullishOB(3);

    // Negative test: does not wick above top
    mock_highs[1] = 1.1015; // No wick above top
    mock_lows[1] = 1.1010;
    mock_closes[1] = 1.1015;

    breaker.Update();

    double entry = 0, sl = 0;
    bool triggered = breaker.BearishBreakerTriggered(entry, sl);

    assert(triggered == false);

    std::cout << "TestBearishBreakerNoTrigger passed!" << std::endl;
}

int main() {
    TestBullishBreakerTrigger();
    TestBullishBreakerNoTrigger();
    TestBearishBreakerTrigger();
    TestBearishBreakerNoTrigger();
    std::cout << "All tests passed successfully!" << std::endl;
    return 0;
}
