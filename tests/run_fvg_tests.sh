#!/bin/bash
set -e

echo "Compiling tests..."
g++ -std=c++11 tests/test_fvg_nearest_entry.cpp -o tests/test_fvg_nearest_entry

echo "Running tests..."
./tests/test_fvg_nearest_entry
