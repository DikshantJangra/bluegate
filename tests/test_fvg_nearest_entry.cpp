#include <iostream>
#include <vector>
#include <cmath>
#include <cfloat>
#include <cassert>

using namespace std;

// Mocked env
#define string std::string
#define color int
#define datetime long long
#define ENUM_TIMEFRAMES int
#define MathAbs std::abs
#define IntegerToString std::to_string

#define clrDodgerBlue 1
#define clrOrangeRed 2
#define STYLE_DOT 1
#define OBJ_RECTANGLE 1
#define OBJPROP_COLOR 1
#define OBJPROP_STYLE 2
#define OBJPROP_WIDTH 3
#define OBJPROP_FILL 4
#define OBJPROP_BACK 5
#define OBJPROP_PRICE 6
#define PERIOD_M1 1

struct Bar {
    double open;
    double high;
    double low;
    double close;
    datetime time;
};
std::vector<Bar> mock_bars(3);

double iOpen(string, int, int shift) { return mock_bars[shift].open; }
double iClose(string, int, int shift) { return mock_bars[shift].close; }
double iHigh(string, int, int shift) { return mock_bars[shift].high; }
double iLow(string, int, int shift) { return mock_bars[shift].low; }
datetime iTime(string, int, int shift) { return mock_bars[shift].time; }

int PeriodSeconds(int tf) { return 60; }
bool ObjectCreate(long, string, int, int, datetime, double, datetime=0, double=0) { return true; }
bool ObjectSetInteger(long, string, int, long) { return true; }
bool ObjectSetDouble(long, string, int, double) { return true; }
bool ObjectDelete(long, string) { return true; }
bool ObjectMove(long, string, int, datetime, double) { return true; }

#include "../core/FVG.mqh"

void createBullFVG(CFVG& fvg, double high2, double low0, datetime time2) {
    mock_bars[2] = {1.0, high2, 0.9, 1.0, time2};
    mock_bars[1] = {1.0, 2.0, 1.0, 1.9, time2 + 60};
    mock_bars[0] = {1.9, 2.5, low0, 2.0, time2 + 120};
    mock_bars[1].close = low0 + 0.1; // Safe mock price that won't trigger fill
    fvg.Update();
}

void test_NearestEntry() {
    CFVG fvg;
    fvg.Init("EURUSD", PERIOD_M1, false);

    // 1. No FVG scenario
    mock_bars[1].close = 1.5;
    assert(fvg.NearestEntry(FVG_BULL) == 0.0);

    // 2. Single FVG scenario
    createBullFVG(fvg, 1.2, 1.8, 1000); // Midpoint = 1.5
    assert(fvg.Count() == 1);
    mock_bars[1].close = 1.0;
    assert(fvg.NearestEntry(FVG_BULL) == 1.5);

    // 3. Multiple FVGs scenario
    // To not fill FVG 0 (mid=1.5, bottom=1.2), mock_bars[1].close during Update must be >= 1.2
    createBullFVG(fvg, 2.2, 2.8, 2000); // Midpoint = 2.5. mock_bars[1].close will be 2.9 (>=1.2)
    assert(fvg.Count() == 2);

    mock_bars[1].close = 2.1; // |1.5 - 2.1| = 0.6, |2.5 - 2.1| = 0.4. Nearest is 2.5
    assert(fvg.NearestEntry(FVG_BULL) == 2.5);

    mock_bars[1].close = 1.9; // |1.5 - 1.9| = 0.4, |2.5 - 1.9| = 0.6. Nearest is 1.5
    assert(fvg.NearestEntry(FVG_BULL) == 1.5);

    // 4. Time filter scenario
    mock_bars[1].close = 1.9;
    assert(fvg.NearestEntry(FVG_BULL, 1500) == 2.5); // FVG 0 (time=1000) is filtered out

    // 5. Type mismatch scenario
    mock_bars[1].close = 1.9;
    assert(fvg.NearestEntry(FVG_BEAR) == 0.0);

    // 6. Filled FVG scenario
    // We update to simulate price dropping below the bottom of FVG 0 (1.2)
    mock_bars[2] = {1.0, 1.2, 0.9, 1.0, 3000};
    mock_bars[1] = {1.0, 1.2, 1.0, 1.1, 3060}; // close = 1.1 < 1.2
    mock_bars[0] = {1.1, 1.5, 1.0, 1.2, 3120};
    fvg.Update();

    // FVG 0 should be filled, FVG 1 should also be filled because 1.1 < 2.2 (bottom of FVG 1)
    assert(fvg.GetFVG(0).filled == true);
    assert(fvg.GetFVG(1).filled == true);

    mock_bars[1].close = 1.9;
    assert(fvg.NearestEntry(FVG_BULL) == 0.0);

    std::cout << "All tests passed successfully!" << std::endl;
}

int main() {
    test_NearestEntry();
    return 0;
}
