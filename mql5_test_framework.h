#pragma once
#include <string>
#include <vector>
#include <iostream>
#include <cmath>
#include <cfloat>
#include <cassert>

typedef std::string string;
typedef long long datetime;
typedef int ENUM_TIMEFRAMES;
typedef int color;

#define clrDodgerBlue 1
#define clrOrangeRed 2

#define PERIOD_CURRENT 0
#define STYLE_DOT 0
#define OBJ_RECTANGLE 0
#define OBJPROP_COLOR 0
#define OBJPROP_STYLE 0
#define OBJPROP_WIDTH 0
#define OBJPROP_FILL 0
#define OBJPROP_BACK 0
#define OBJPROP_PRICE 0

inline int PeriodSeconds(int tf) { return 60; }
inline string IntegerToString(int id) { return std::to_string(id); }

inline void ObjectCreate(int chart_id, string name, int type, int sub_window, datetime time1, double price1, datetime time2, double price2) {}
inline void ObjectSetInteger(int chart_id, string name, int prop_id, long prop_value) {}
inline void ObjectSetDouble(int chart_id, string name, int prop_id, double prop_value) {}
inline void ObjectDelete(int chart_id, string name) {}
inline void ObjectMove(int chart_id, string name, int point_index, datetime time, double price) {}
inline double MathAbs(double val) { return std::abs(val); }
inline double MathMax(double val1, double val2) { return std::max(val1, val2); }
inline double MathMin(double val1, double val2) { return std::min(val1, val2); }

struct Candle {
    double open;
    double close;
    double high;
    double low;
    datetime time;
};

extern std::vector<Candle> mock_candles;

inline double iOpen(string symbol, int tf, int shift) { return mock_candles[shift].open; }
inline double iClose(string symbol, int tf, int shift) { return mock_candles[shift].close; }
inline double iHigh(string symbol, int tf, int shift) { return mock_candles[shift].high; }
inline double iLow(string symbol, int tf, int shift) { return mock_candles[shift].low; }
inline datetime iTime(string symbol, int tf, int shift) { return mock_candles[shift].time; }

class TestRunner {
    int passed;
    int failed;
public:
    TestRunner() : passed(0), failed(0) {}

    void Run(const std::string& name, void (*test_func)()) {
        std::cout << "Running " << name << "... ";
        try {
            test_func();
            std::cout << "PASSED" << std::endl;
            passed++;
        } catch (const std::exception& e) {
            std::cout << "FAILED: " << e.what() << std::endl;
            failed++;
        } catch (...) {
            std::cout << "FAILED (unknown exception)" << std::endl;
            failed++;
        }
    }

    void Summary() {
        std::cout << "\nTest Summary: " << passed << " passed, " << failed << " failed." << std::endl;
        if (failed > 0) exit(1);
    }
};
