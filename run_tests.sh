#!/bin/bash
set -e

echo "Compiling tests..."
g++ -std=c++11 tests/test_fvg.cpp -o tests/test_fvg

echo "Running tests..."
./tests/test_fvg
