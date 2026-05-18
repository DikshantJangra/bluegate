//+------------------------------------------------------------------+
//| TestFramework.mqh — Minimal Unit Testing Framework for MQL5     |
//+------------------------------------------------------------------+
#pragma once

int g_testsPassed = 0;
int g_testsFailed = 0;

void AssertEqualString(string expected, string actual, string testName)
{
   if(expected == actual)
   {
      Print("[PASS] ", testName);
      g_testsPassed++;
   }
   else
   {
      Print("[FAIL] ", testName, " - Expected: ", expected, ", Actual: ", actual);
      g_testsFailed++;
   }
}

void AssertEqualInt(int expected, int actual, string testName)
{
   if(expected == actual)
   {
      Print("[PASS] ", testName);
      g_testsPassed++;
   }
   else
   {
      Print("[FAIL] ", testName, " - Expected: ", expected, ", Actual: ", actual);
      g_testsFailed++;
   }
}

void AssertTrue(bool condition, string testName)
{
   if(condition)
   {
      Print("[PASS] ", testName);
      g_testsPassed++;
   }
   else
   {
      Print("[FAIL] ", testName, " - Expected: true, Actual: false");
      g_testsFailed++;
   }
}

void PrintTestResults()
{
   Print("=========================================");
   Print("TEST RESULTS: ", g_testsPassed, " Passed, ", g_testsFailed, " Failed.");
   Print("=========================================");
}
