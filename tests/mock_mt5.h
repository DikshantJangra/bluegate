#pragma once

#ifdef __cplusplus
#include <iostream>
#include <string>

using namespace std;

typedef int ENUM_TIMEFRAMES;
#define PERIOD_M15 15

typedef long long datetime;
typedef string String;
#define Print(msg) cout << msg << endl;

enum ENUM_ORDER_TYPE {
    ORDER_TYPE_BUY,
    ORDER_TYPE_SELL
};

double iHigh(string symbol, ENUM_TIMEFRAMES tf, int index) { return 0.0; }
double iLow(string symbol, ENUM_TIMEFRAMES tf, int index) { return 0.0; }
// double iClose(string symbol, ENUM_TIMEFRAMES tf, int index) { return 0.0; } // mocked in test
// datetime iTime(string symbol, ENUM_TIMEFRAMES tf, int index) { return 0; } // mocked in test
#endif
