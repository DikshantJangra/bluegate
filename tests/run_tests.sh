#!/bin/bash
set -e

echo "Compiling tests..."
g++ -I. tests/TestSwingStructure.cpp -o tests/TestSwingStructure_bin

echo "Running tests..."
./tests/TestSwingStructure_bin
