#pragma once

#include <iostream>
#include <string>

using namespace std;

typedef long long datetime;
typedef int ENUM_TIMEFRAMES;
typedef int ENUM_ORDER_TYPE;

#define ORDER_TYPE_BUY 0
#define ORDER_TYPE_SELL 1

double iHigh(string symbol, ENUM_TIMEFRAMES tf, int shift);
double iLow(string symbol, ENUM_TIMEFRAMES tf, int shift);
double iClose(string symbol, ENUM_TIMEFRAMES tf, int shift);
datetime iTime(string symbol, ENUM_TIMEFRAMES tf, int shift);
