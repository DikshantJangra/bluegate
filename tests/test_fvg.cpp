#include <iostream>
#include <string>
#include <cmath>
#include <cassert>

using namespace std;

// --- MQL5 Mock Types ---
typedef string mql_string;
#define string mql_string
typedef long datetime;
typedef int color;

// --- MQL5 Mock Enums and Constants ---
enum ENUM_TIMEFRAMES { PERIOD_H1 = 1 };
enum ENUM_OBJECT { OBJ_RECTANGLE = 1 };
enum ENUM_OBJECT_PROPERTY_INTEGER { OBJPROP_COLOR, OBJPROP_STYLE, OBJPROP_WIDTH, OBJPROP_FILL, OBJPROP_BACK };
enum ENUM_OBJECT_PROPERTY_DOUBLE { OBJPROP_PRICE };

#define STYLE_DOT 1
#define clrDodgerBlue 1
#define clrOrangeRed 2

// --- Mock State tracking ---
int mock_objects_created = 0;
int mock_objects_deleted = 0;
string mock_last_name = "";
color mock_last_color = 0;

// Reset mock state before tests
void ResetMocks() {
    mock_objects_created = 0;
    mock_objects_deleted = 0;
    mock_last_name = "";
    mock_last_color = 0;
}

// --- MQL5 Built-in Mock Implementations ---
int PeriodSeconds(ENUM_TIMEFRAMES tf) { return 3600; }
string IntegerToString(int id) { return std::to_string(id); }

bool MockObjectCreate(long chart_id, string name, int type, int sub_window, datetime time1, double price1, datetime time2, double price2) {
    mock_objects_created++;
    mock_last_name = name;
    return true;
}

bool MockObjectSetInteger(long chart_id, string name, int prop_id, long prop_value) {
    if (prop_id == OBJPROP_COLOR) {
        mock_last_color = prop_value;
    }
    return true;
}
bool MockObjectSetDouble(long chart_id, string name, int prop_id, double prop_value) { return true; }
bool MockObjectDelete(long chart_id, string name) {
    mock_objects_deleted++;
    return true;
}
bool MockObjectMove(long chart_id, string name, int point_index, datetime time, double price) { return true; }

#define ObjectCreate MockObjectCreate
#define ObjectSetInteger MockObjectSetInteger
#define ObjectSetDouble MockObjectSetDouble
#define ObjectDelete MockObjectDelete
#define ObjectMove MockObjectMove

// Price data mocks that create a Bullish FVG
double iOpen(string symbol, ENUM_TIMEFRAMES tf, int shift) { return 1.0; }
double iClose(string symbol, ENUM_TIMEFRAMES tf, int shift) { return 1.5; }
double iHigh(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if (shift == 2) return 1.1; // candle[2].high = 1.1
    if (shift == 1) return 1.6; // candle[1].high = 1.6 (strong bull)
    if (shift == 0) return 1.4; // candle[0].high = 1.4
    return 1.2;
}
double iLow(string symbol, ENUM_TIMEFRAMES tf, int shift) {
    if (shift == 2) return 1.0; // candle[2].low = 1.0
    if (shift == 1) return 0.9; // candle[1].low = 0.9
    if (shift == 0) return 1.3; // candle[0].low = 1.3 (l0 > h2, 1.3 > 1.1, FVG formed!)
    return 0.9;
}
datetime iTime(string symbol, ENUM_TIMEFRAMES tf, int shift) { return 10000; }

double MathAbs(double val) { return std::abs(val); }
#define DBL_MAX 1.79769e+308

// Include the target file under test
#include "../core/FVG.mqh"

// --- Tests ---

void TestDrawRect_WithDrawObjectsFalse() {
    ResetMocks();
    CFVG fvg;
    fvg.Init("EURUSD", PERIOD_H1, false);

    fvg.Update();

    // An FVG should be found by price logic
    assert(fvg.Count() == 1);

    // DrawRect should NOT call ObjectCreate
    assert(mock_objects_created == 0);
    cout << "PASS: TestDrawRect_WithDrawObjectsFalse" << endl;
}

void TestDrawRect_WithDrawObjectsTrue() {
    ResetMocks();
    CFVG fvg;
    fvg.Init("EURUSD", PERIOD_H1, true);

    fvg.Update();

    // An FVG should be found by price logic
    assert(fvg.Count() == 1);

    // DrawRect SHOULD call ObjectCreate
    assert(mock_objects_created == 1);

    // Name should end with 0 (idx 0)
    assert(mock_last_name == "BG_FVG_0");

    // FVG is bullish so color should be clrDodgerBlue
    assert(mock_last_color == clrDodgerBlue);

    cout << "PASS: TestDrawRect_WithDrawObjectsTrue" << endl;
}

int main() {
    cout << "Running FVG Tests..." << endl;
    TestDrawRect_WithDrawObjectsFalse();
    TestDrawRect_WithDrawObjectsTrue();
    cout << "All tests passed!" << endl;
    return 0;
}
