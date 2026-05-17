#include "../mql5_test_framework.h"
#include "../core/FVG.mqh"

std::vector<Candle> mock_candles;

void setup_bullish_fvg() {
    mock_candles.clear();
    mock_candles.resize(3);

    // Candle 2
    mock_candles[2] = {1.0, 1.1, 1.2, 0.9, 1000};

    // Candle 1 (Strong bull)
    // body: 1.9 - 1.1 = 0.8
    // range: 1.95 - 1.05 = 0.9
    // 0.8 > 0.9 * 0.6 (0.54)
    mock_candles[1] = {1.1, 1.9, 1.95, 1.05, 2000};

    // Candle 0 (Gap to 2's high)
    mock_candles[0] = {1.9, 2.0, 2.1, 1.5, 3000}; // Low is 1.5, candle 2 high is 1.2 -> Gap of 0.3
}

void setup_bearish_fvg() {
    mock_candles.clear();
    mock_candles.resize(3);

    // Candle 2
    mock_candles[2] = {2.0, 1.9, 2.1, 1.8, 1000};

    // Candle 1 (Strong bear)
    mock_candles[1] = {1.9, 1.1, 1.95, 1.05, 2000};

    // Candle 0 (Gap to 2's low)
    mock_candles[0] = {1.1, 1.0, 1.5, 0.9, 3000}; // High is 1.5, candle 2 low is 1.8 -> Gap of 0.3
}

void test_bullish_fvg_created() {
    setup_bullish_fvg();
    CFVG fvg;
    fvg.Init("EURUSD", 0, false);
    fvg.Update();

    assert(fvg.Count() == 1);
    FVGZone zone = fvg.GetFVG(0);
    assert(zone.type == FVG_BULL);
    assert(zone.bottom == 1.2); // h2
    assert(zone.top == 1.5);    // l0
    assert(zone.filled == false);
}

void test_bearish_fvg_created() {
    setup_bearish_fvg();
    CFVG fvg;
    fvg.Init("EURUSD", 0, false);
    fvg.Update();

    assert(fvg.Count() == 1);
    FVGZone zone = fvg.GetFVG(0);
    assert(zone.type == FVG_BEAR);
    assert(zone.top == 1.8);    // l2
    assert(zone.bottom == 1.5); // h0
    assert(zone.filled == false);
}

void test_no_fvg_weak_displacement() {
    setup_bullish_fvg();
    // make candle 1 weak bull (body <= 60% of range)
    mock_candles[1].open = 1.1;
    mock_candles[1].close = 1.2;
    mock_candles[1].low = 1.0;
    mock_candles[1].high = 1.95;

    CFVG fvg;
    fvg.Init("EURUSD", 0, false);
    fvg.Update();

    assert(fvg.Count() == 0);
}

void test_fvg_filled() {
    setup_bullish_fvg();
    CFVG fvg;
    fvg.Init("EURUSD", 0, false);
    fvg.Update(); // FVG created based on bars [0, 1, 2]

    // Now simulate price action filling the FVG
    // FVG bottom is 1.2 (h2). To fill, price must go < 1.2

    // Next update, the new bar 1 is weak bearish and closes below the FVG bottom
    // We shift our mock candles
    mock_candles.insert(mock_candles.begin(), {1.5, 1.1, 1.6, 1.0, 4000}); // New bar 0 (doesn't matter for fill)
    // Now the old bar 0 is bar 1. Let's modify bar 1 to have closed below bottom
    mock_candles[1].close = 1.15; // < 1.2

    fvg.Update();

    assert(fvg.Count() == 1); // Still 1 FVG recorded
    FVGZone zone = fvg.GetFVG(0);
    assert(zone.filled == true); // Should be filled
}

void test_fvg_nearest_entry() {
    setup_bullish_fvg();
    CFVG fvg;
    fvg.Init("EURUSD", 0, false);
    fvg.Update();

    // Midpoint is (1.5 + 1.2) / 2 = 1.35
    double entry = fvg.NearestEntry(FVG_BULL);
    assert(entry == 1.35);

    // No bearish FVG
    double bear_entry = fvg.NearestEntry(FVG_BEAR);
    assert(bear_entry == 0.0);
}

int main() {
    TestRunner runner;
    runner.Run("test_bullish_fvg_created", test_bullish_fvg_created);
    runner.Run("test_bearish_fvg_created", test_bearish_fvg_created);
    runner.Run("test_no_fvg_weak_displacement", test_no_fvg_weak_displacement);
    runner.Run("test_fvg_filled", test_fvg_filled);
    runner.Run("test_fvg_nearest_entry", test_fvg_nearest_entry);
    runner.Summary();
    return 0;
}
