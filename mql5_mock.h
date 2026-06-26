#pragma once
#include <string>
#include <cmath>
#include <vector>
#include <iostream>

typedef std::string string;
typedef long datetime;
typedef int ENUM_TIMEFRAMES;
#define PERIOD_H1 16385
#define SERIES_BARS_COUNT 0
#define SYMBOL_DIGITS 0
#define SYMBOL_POINT 1

inline double MathAbs(double val) { return std::abs(val); }
template<typename T> inline T MathMax(T a, T b) { return a > b ? a : b; }
template<typename T> inline T MathMin(T a, T b) { return a < b ? a : b; }

inline int SymbolInfoInteger(string symbol, int prop) { return 5; }
inline double SymbolInfoDouble(string symbol, int prop) { return 0.00001; }
inline long SeriesInfoInteger(string symbol, ENUM_TIMEFRAMES tf, int prop) { return 1000; }
inline double iHigh(string symbol, ENUM_TIMEFRAMES tf, int shift) { return 1.0; }
inline double iLow(string symbol, ENUM_TIMEFRAMES tf, int shift) { return 0.9; }
inline datetime iTime(string symbol, ENUM_TIMEFRAMES tf, int shift) { return 1000000; }
inline double iClose(string symbol, ENUM_TIMEFRAMES tf, int shift) { return 0.95; }
