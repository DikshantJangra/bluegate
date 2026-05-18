#!/bin/bash

# Ensure we exit on failure
set -e

echo "Compiling tests..."
g++ -std=c++11 tests/test_runner.cpp -o tests/runner

echo "Running tests..."
./tests/runner

echo "Cleaning up..."
rm tests/runner

echo "All tests passed successfully!"
