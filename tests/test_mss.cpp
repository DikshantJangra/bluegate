#include <iostream>
#include <string>
#include <cassert>
#include <cmath>

using namespace std;

// MT5 Mocks
typedef string ENUM_TIMEFRAMES;
typedef long datetime;

// Global mock state
double g_iClose_1 = 0.0;

double mock_iClose(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if(shift == 1) return g_iClose_1;
    return 0.0;
}

#define iClose mock_iClose

inline datetime TimeCurrent() { return 1000000; }
inline int PeriodSeconds(ENUM_TIMEFRAMES tf) { return 3600; }
inline double MathAbs(double val) { return std::abs(val); }

#include "../core/MSS.mqh"

void test_mss_bullish() {
    cout << "Running test_mss_bullish..." << endl;
    CMSS mss;
    mss.Init("EURUSD", "H1");

    // 1. Initially no MSS
    assert(mss.IsBullMSSConfirmed() == false);

    // 2. Sweep occurs, arming Bullish MSS with swingHigh = 1.1000
    mss.ArmBullishMSS(1.0500, TimeCurrent(), 1.1000);

    // 3. Update with price below swing high
    g_iClose_1 = 1.0900;
    mss.Update(1.1000, 1.0000);
    assert(mss.IsBullMSSConfirmed() == false);

    // 4. Update with price above swing high
    g_iClose_1 = 1.1100;
    mss.Update(1.1000, 1.0000);
    assert(mss.IsBullMSSConfirmed() == true);

    cout << "test_mss_bullish passed!" << endl;
}

void test_mss_bearish() {
    cout << "Running test_mss_bearish..." << endl;
    CMSS mss;
    mss.Init("EURUSD", "H1");

    // 1. Initially no MSS
    assert(mss.IsBearMSSConfirmed() == false);

    // 2. Sweep occurs, arming Bearish MSS with swingLow = 1.0500
    mss.ArmBearishMSS(1.1000, TimeCurrent(), 1.0500);

    // 3. Update with price above swing low
    g_iClose_1 = 1.0600;
    mss.Update(1.1500, 1.0500);
    assert(mss.IsBearMSSConfirmed() == false);

    // 4. Update with price below swing low
    g_iClose_1 = 1.0400;
    mss.Update(1.1500, 1.0500);
    assert(mss.IsBearMSSConfirmed() == true);

    cout << "test_mss_bearish passed!" << endl;
}

void test_mss_invalidation() {
    cout << "Running test_mss_invalidation..." << endl;
    CMSS mss;
    mss.Init("EURUSD", "H1");

    // Bullish invalidation
    mss.ArmBullishMSS(1.0500, TimeCurrent(), 1.1000);

    // Price drops below sweep low
    g_iClose_1 = 1.0400;
    mss.Update(1.1000, 1.0000);
    assert(mss.IsBullMSSConfirmed() == false);

    g_iClose_1 = 1.1100; // Break above high later
    mss.Update(1.1000, 1.0000);
    assert(mss.IsBullMSSConfirmed() == false); // Should not be confirmed since it was invalidated

    // Bearish invalidation
    mss.ArmBearishMSS(1.1000, TimeCurrent(), 1.0500);

    // Price rises above sweep high
    g_iClose_1 = 1.1100;
    mss.Update(1.1500, 1.0500);
    assert(mss.IsBearMSSConfirmed() == false);

    g_iClose_1 = 1.0400; // Break below low later
    mss.Update(1.1500, 1.0500);
    assert(mss.IsBearMSSConfirmed() == false); // Should not be confirmed since it was invalidated

    cout << "test_mss_invalidation passed!" << endl;
}

int main() {
    test_mss_bullish();
    test_mss_bearish();
    test_mss_invalidation();
    cout << "All tests passed!" << endl;
    return 0;
}
