#include <iostream>
#include <string>
#include <cassert>
#include <vector>

using namespace std;

// MT5 Mocks
typedef string ENUM_TIMEFRAMES;
enum ENUM_ORDER_TYPE { ORDER_TYPE_BUY, ORDER_TYPE_SELL };
typedef long datetime;

// Global state for mocks
double g_iClose_1 = 0.0;
double g_h0 = 0.0, g_h1 = 0.0, g_h2 = 0.0;
double g_l0 = 0.0, g_l1 = 0.0, g_l2 = 0.0;
datetime g_t2 = 0;

double mock_iClose(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if(shift == 1) return g_iClose_1;
    return 0.0;
}
double mock_iHigh(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if(shift == 1) return g_h0;
    if(shift == 2) return g_h1;
    if(shift == 3) return g_h2;
    return 0.0;
}
double mock_iLow(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if(shift == 1) return g_l0;
    if(shift == 2) return g_l1;
    if(shift == 3) return g_l2;
    return 0.0;
}
datetime mock_iTime(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if(shift == 2) return g_t2;
    return 0;
}

#define iClose mock_iClose
#define iHigh mock_iHigh
#define iLow mock_iLow
#define iTime mock_iTime

#include "core/MSS.mqh"

void inject_swing_high(CSwingStructure& swing, double price) {
    g_h1 = price;
    g_h0 = price - 1.0;
    g_h2 = price - 1.0;

    // Make sure we don't accidentally trigger swing low
    g_l1 = price - 2.0;
    g_l0 = price - 3.0;
    g_l2 = price - 3.0;

    swing.Update();
}

void inject_swing_low(CSwingStructure& swing, double price) {
    g_l1 = price;
    g_l0 = price + 1.0;
    g_l2 = price + 1.0;

    // Make sure we don't accidentally trigger swing high
    g_h1 = price + 2.0;
    g_h0 = price + 3.0;
    g_h2 = price + 3.0;

    swing.Update();
}

void test_mss_bullish() {
    cout << "Running test_mss_bullish..." << endl;
    CSwingStructure swing;
    swing.Init("EURUSD", "H1");

    CMSS mss;
    mss.Init("EURUSD", "H1", &swing);

    // 1. Initially no MSS
    assert(mss.IsBullMSSConfirmed() == false);

    // 2. Set a swing high
    inject_swing_high(swing, 1.1000);
    assert(swing.LastSwingHigh() == 1.1000);

    // 3. Sweep occurs
    mss.ArmBullishMSS(1.0500, 123456);

    // 4. Update with price below swing high
    g_iClose_1 = 1.0900;
    mss.Update();
    assert(mss.IsBullMSSConfirmed() == false);

    // 5. Update with price above swing high
    g_iClose_1 = 1.1100;
    mss.Update();
    assert(mss.IsBullMSSConfirmed() == true);

    cout << "test_mss_bullish passed!" << endl;
}

void test_mss_bearish() {
    cout << "Running test_mss_bearish..." << endl;
    CSwingStructure swing;
    swing.Init("EURUSD", "H1");

    CMSS mss;
    mss.Init("EURUSD", "H1", &swing);

    // 1. Initially no MSS
    assert(mss.IsBearMSSConfirmed() == false);

    // 2. Set a swing low
    inject_swing_low(swing, 1.0500);
    assert(swing.LastSwingLow() == 1.0500);

    // 3. Sweep occurs
    mss.ArmBearishMSS(1.1000, 123456);

    // 4. Update with price above swing low
    g_iClose_1 = 1.0600;
    mss.Update();
    assert(mss.IsBearMSSConfirmed() == false);

    // 5. Update with price below swing low
    g_iClose_1 = 1.0400;
    mss.Update();
    assert(mss.IsBearMSSConfirmed() == true);

    cout << "test_mss_bearish passed!" << endl;
}

void test_mss_invalidation() {
    cout << "Running test_mss_invalidation..." << endl;
    CSwingStructure swing;
    swing.Init("EURUSD", "H1");

    CMSS mss;
    mss.Init("EURUSD", "H1", &swing);

    // Bullish invalidation
    inject_swing_high(swing, 1.1000);
    mss.ArmBullishMSS(1.0500, 123456);

    // Price drops below sweep low
    g_iClose_1 = 1.0400;
    mss.Update();
    assert(mss.IsBullMSSConfirmed() == false);
    // Arming should be cancelled

    g_iClose_1 = 1.1100; // Break above high later
    mss.Update();
    assert(mss.IsBullMSSConfirmed() == false); // Should not be confirmed since it was invalidated

    // Bearish invalidation
    inject_swing_low(swing, 1.0500);
    mss.ArmBearishMSS(1.1000, 123456);

    // Price rises above sweep high
    g_iClose_1 = 1.1100;
    mss.Update();
    assert(mss.IsBearMSSConfirmed() == false);

    g_iClose_1 = 1.0400; // Break below low later
    mss.Update();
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
