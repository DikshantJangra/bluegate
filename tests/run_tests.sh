#!/bin/bash

# Simple test runner for C++ mock tests
set -e

# Compile tests and execute.
echo "Compiling tests..."
g++ -std=c++11 tests/test_fvg.cpp -o tests/test_fvg.out

echo "Running tests..."
./tests/test_fvg.out

echo "Cleaning up..."
rm -f tests/test_fvg.out

echo "Test suite completed successfully."
