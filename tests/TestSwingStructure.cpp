#include <iostream>
#include <string>
#include <vector>

// Mocking MQL5 built-ins
typedef std::string string;
typedef long datetime;

enum ENUM_TIMEFRAMES {
    PERIOD_M1 = 1,
    PERIOD_M5 = 5,
    PERIOD_H1 = 60
};

enum ENUM_ORDER_TYPE {
    ORDER_TYPE_BUY = 0,
    ORDER_TYPE_SELL = 1
};

// Mock data structures
struct MockCandle {
    double high, low, close;
    datetime time;
};

std::vector<MockCandle> mock_series; // 0-indexed in vector, shift-indexed in MQL

// Mock MQL5 functions
double iHigh(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if (shift < mock_series.size()) return mock_series[shift].high;
    return 0.0;
}

double iLow(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if (shift < mock_series.size()) return mock_series[shift].low;
    return 0.0;
}

double iClose(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if (shift < mock_series.size()) return mock_series[shift].close;
    return 0.0;
}

datetime iTime(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if (shift < mock_series.size()) return mock_series[shift].time;
    return 0;
}

#include "../core/SwingStructure.mqh"

void SetupMockSeries(std::vector<MockCandle> series) {
    mock_series = series;
}

#define ASSERT(cond, msg) if (!(cond)) { std::cout << "FAIL: " << msg << std::endl; } else { std::cout << "PASS: " << msg << std::endl; }

void TestSwingHigh() {
    CSwingStructure ss;
    ss.Init("EURUSD", PERIOD_H1);

    mock_series.resize(4);

    mock_series[0] = {0,0,0,0}; // unused bar 0
    mock_series[1] = {1.05, 1.0, 1.0, 100}; // bar 1 (lower high)
    mock_series[2] = {1.10, 1.0, 1.0, 200}; // bar 2 (highest)
    mock_series[3] = {1.08, 1.0, 1.0, 300}; // bar 3 (lower high)

    ss.Update();

    ASSERT(ss.Count() == 1, "SwingHigh: Count == 1");
    ASSERT(ss.LastSwingHigh() == 1.10, "SwingHigh: LastSwingHigh == 1.10");
}

void TestSwingLow() {
    CSwingStructure ss;
    ss.Init("EURUSD", PERIOD_H1);

    mock_series.resize(4);

    mock_series[0] = {0,0,0,0}; // unused bar 0
    mock_series[1] = {1.0, 1.05, 1.0, 100}; // bar 1 (higher low)
    mock_series[2] = {1.0, 1.00, 1.0, 200}; // bar 2 (lowest)
    mock_series[3] = {1.0, 1.08, 1.0, 300}; // bar 3 (higher low)

    ss.Update();

    ASSERT(ss.Count() == 1, "SwingLow: Count == 1");
    ASSERT(ss.LastSwingLow() == 1.00, "SwingLow: LastSwingLow == 1.00");
}

void TestHigherHigh() {
    CSwingStructure ss;
    ss.Init("EURUSD", PERIOD_H1);

    mock_series.resize(4);

    // Setup first swing high
    mock_series[0] = {0,0,0,0};
    mock_series[1] = {1.05, 1.0, 1.0, 100};
    mock_series[2] = {1.10, 1.0, 1.0, 200};
    mock_series[3] = {1.08, 1.0, 1.0, 300};
    ss.Update();

    // Setup second swing high (higher)
    mock_series[1] = {1.15, 1.0, 1.0, 400};
    mock_series[2] = {1.20, 1.0, 1.0, 500};
    mock_series[3] = {1.18, 1.0, 1.0, 600};
    ss.Update();

    ASSERT(ss.Count() == 2, "HigherHigh: Count == 2");
    ASSERT(ss.IsHigherHigh() == true, "HigherHigh: IsHigherHigh == true");
}

void TestLowerLow() {
    CSwingStructure ss;
    ss.Init("EURUSD", PERIOD_H1);

    mock_series.resize(4);

    // Setup first swing low
    mock_series[0] = {0,0,0,0};
    mock_series[1] = {1.0, 1.10, 1.0, 100};
    mock_series[2] = {1.0, 1.05, 1.0, 200};
    mock_series[3] = {1.0, 1.08, 1.0, 300};
    ss.Update();

    // Setup second swing low (lower)
    mock_series[1] = {1.0, 1.02, 1.0, 400};
    mock_series[2] = {1.0, 1.00, 1.0, 500};
    mock_series[3] = {1.0, 1.03, 1.0, 600};
    ss.Update();

    ASSERT(ss.Count() == 2, "LowerLow: Count == 2");
    ASSERT(ss.IsLowerLow() == true, "LowerLow: IsLowerLow == true");
}

void TestEqualHigh() {
    CSwingStructure ss;
    ss.Init("EURUSD", PERIOD_H1);

    mock_series.resize(4);

    // Setup first swing high
    mock_series[0] = {0,0,0,0};
    mock_series[1] = {1.05, 1.0, 1.0, 100};
    mock_series[2] = {1.10, 1.0, 1.0, 200};
    mock_series[3] = {1.08, 1.0, 1.0, 300};
    ss.Update();

    // Setup second swing high (equal)
    mock_series[1] = {1.05, 1.0, 1.0, 400};
    mock_series[2] = {1.10, 1.0, 1.0, 500};
    mock_series[3] = {1.08, 1.0, 1.0, 600};
    ss.Update();

    // In current implementation, if price is same, it ignores it to avoid duplicates
    ASSERT(ss.Count() == 1, "EqualHigh: Count == 1 (duplicate ignored)");
}

void TestBOSBullish() {
    CSwingStructure ss;
    ss.Init("EURUSD", PERIOD_H1);

    mock_series.resize(4);

    // Setup first swing high
    mock_series[0] = {0,0,0,0};
    mock_series[1] = {1.05, 1.0, 1.0, 100};
    mock_series[2] = {1.10, 1.0, 1.0, 200};
    mock_series[3] = {1.08, 1.0, 1.0, 300};
    ss.Update();

    // Simulate close above last swing high
    mock_series[1].close = 1.15;

    ASSERT(ss.IsBreakOfStructure(ORDER_TYPE_BUY) == true, "BOSBullish: Break Of Structure == true");
}

void TestBOSBearish() {
    CSwingStructure ss;
    ss.Init("EURUSD", PERIOD_H1);

    mock_series.resize(4);

    // Setup first swing low
    mock_series[0] = {0,0,0,0};
    mock_series[1] = {1.0, 1.10, 1.0, 100};
    mock_series[2] = {1.0, 1.05, 1.0, 200};
    mock_series[3] = {1.0, 1.08, 1.0, 300};
    ss.Update();

    // Simulate close below last swing low
    mock_series[1].close = 1.00;

    ASSERT(ss.IsBreakOfStructure(ORDER_TYPE_SELL) == true, "BOSBearish: Break Of Structure == true");
}

void TestMAX_SWINGS() {
    CSwingStructure ss;
    ss.Init("EURUSD", PERIOD_H1);

    mock_series.resize(4);
    mock_series[0] = {0,0,0,0};

    // MAX_SWINGS is 5
    for(int i = 0; i < 7; i++) {
        // Setup a swing high (incremental to easily distinguish)
        mock_series[1] = {1.05 + i, 1.0, 1.0, 100};
        mock_series[2] = {1.10 + i, 1.0, 1.0, 200};
        mock_series[3] = {1.08 + i, 1.0, 1.0, 300};
        ss.Update();
    }

    ASSERT(ss.Count() == 5, "MAX_SWINGS: Count == 5 (capped at MAX_SWINGS)");
    ASSERT(ss.LastSwingHigh() == 1.10 + 6, "MAX_SWINGS: LastSwingHigh holds the most recent");
    ASSERT(ss.GetSwing(4).price == 1.10 + 2, "MAX_SWINGS: Oldest swing correctly rotated");
}

int main() {
    std::cout << "Starting tests..." << std::endl;
    TestSwingHigh();
    TestSwingLow();
    TestHigherHigh();
    TestLowerLow();
    TestEqualHigh();
    TestBOSBullish();
    TestBOSBearish();
    TestMAX_SWINGS();
    return 0;
}
