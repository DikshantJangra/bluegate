#include "mock_mql5.h"
#include <cassert>
#include <iostream>

// Globals to mock MQL5 function behavior
double mock_highs[100] = {0};
double mock_lows[100] = {0};
double mock_closes[100] = {0};
datetime mock_times[100] = {0};

double iHigh(string symbol, ENUM_TIMEFRAMES tf, int shift) { return mock_highs[shift]; }
double iLow(string symbol, ENUM_TIMEFRAMES tf, int shift) { return mock_lows[shift]; }
double iClose(string symbol, ENUM_TIMEFRAMES tf, int shift) { return mock_closes[shift]; }
datetime iTime(string symbol, ENUM_TIMEFRAMES tf, int shift) { return mock_times[shift]; }

#include "../core/SwingStructure.mqh"

void reset_mocks() {
    for(int i=0; i<100; i++) {
        mock_highs[i] = 0;
        mock_lows[i] = 0;
        mock_closes[i] = 0;
        mock_times[i] = 0;
    }
}

void test_lower_low_happy_path() {
    CSwingStructure ss;
    ss.Init("EURUSD", 0);
    reset_mocks();

    // First swing low at 1.10
    mock_highs[1] = 1.12; mock_lows[1] = 1.11;
    mock_highs[2] = 1.11; mock_lows[2] = 1.10; // Swing Low
    mock_highs[3] = 1.12; mock_lows[3] = 1.11;
    ss.Update();

    // Second swing low at 1.05 (Lower Low)
    mock_highs[1] = 1.07; mock_lows[1] = 1.06;
    mock_highs[2] = 1.06; mock_lows[2] = 1.05; // Swing Low
    mock_highs[3] = 1.07; mock_lows[3] = 1.06;
    ss.Update();

    assert(ss.IsLowerLow() == true);
    std::cout << "[PASS] test_lower_low_happy_path\n";
}

void test_higher_low() {
    CSwingStructure ss;
    ss.Init("EURUSD", 0);
    reset_mocks();

    // First swing low at 1.05
    mock_highs[1] = 1.07; mock_lows[1] = 1.06;
    mock_highs[2] = 1.06; mock_lows[2] = 1.05; // Swing Low
    mock_highs[3] = 1.07; mock_lows[3] = 1.06;
    ss.Update();

    // Second swing low at 1.10 (Higher Low)
    mock_highs[1] = 1.12; mock_lows[1] = 1.11;
    mock_highs[2] = 1.11; mock_lows[2] = 1.10; // Swing Low
    mock_highs[3] = 1.12; mock_lows[3] = 1.11;
    ss.Update();

    assert(ss.IsLowerLow() == false);
    std::cout << "[PASS] test_higher_low\n";
}

void test_less_than_two_swings() {
    CSwingStructure ss;
    ss.Init("EURUSD", 0);
    reset_mocks();

    // 0 swings
    assert(ss.IsLowerLow() == false);

    // First swing low at 1.10 (only 1 swing)
    mock_highs[1] = 1.12; mock_lows[1] = 1.11;
    mock_highs[2] = 1.11; mock_lows[2] = 1.10; // Swing Low
    mock_highs[3] = 1.12; mock_lows[3] = 1.11;
    ss.Update();

    assert(ss.IsLowerLow() == false);
    std::cout << "[PASS] test_less_than_two_swings\n";
}

int main() {
    std::cout << "Running SwingStructure C++ Tests...\n";
    test_lower_low_happy_path();
    test_higher_low();
    test_less_than_two_swings();
    std::cout << "All SwingStructure C++ Tests Passed.\n";
    return 0;
}
