//+------------------------------------------------------------------+
//|                                             test_EA_Position.mq5 |
//|                                      Copyright 2024, BLUEGATE AI |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.00"
#property script_show_inputs

#include <Trade\Trade.mqh>
#include <Trade\PositionInfo.mqh>
#include "../core/PositionManager.mqh"

//--- Mocking global variables from BLUEGATE_EA.mq5
CTrade        g_trade;
CPositionInfo g_pos;
input int     InpMagicNumber = 202500; // EA magic number

//--- Simple test assertion framework
int tests_run = 0;
int tests_passed = 0;

void Assert(bool condition, string test_name)
{
   tests_run++;
   if(condition)
   {
      Print("[PASS] ", test_name);
      tests_passed++;
   }
   else
   {
      Print("[FAIL] ", test_name);
   }
}

//+------------------------------------------------------------------+
//| Helper to close all positions for testing                        |
//+------------------------------------------------------------------+
void CloseAllPositions()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(g_pos.SelectByIndex(i))
      {
         if(g_pos.Symbol() == _Symbol)
         {
            g_trade.PositionClose(g_pos.Ticket());
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Script program start function                                    |
//+------------------------------------------------------------------+
void OnStart()
{
   if(!MQLInfoInteger(MQL_TESTER))
   {
      Print("Tests must be run in Strategy Tester.");
      return;
   }

   Print("=== Starting HasOpenPosition Tests ===");

   // Initialize Trade object
   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints(10);
   g_trade.SetTypeFilling(ORDER_FILLING_IOC);

   // Ensure clean state (close all existing positions for this symbol)
   CloseAllPositions();

   // Test 1: Happy Path (No Positions)
   Assert(HasOpenPosition(g_pos, _Symbol, InpMagicNumber) == false, "HasOpenPosition() returns false when no positions exist");

   // Test 2: Simulate Open Trade (Matching Magic Number and Symbol)
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);

   if(g_trade.Buy(minLot, _Symbol, ask, 0.0, 0.0, "Test Trade"))
   {
      Assert(HasOpenPosition(g_pos, _Symbol, InpMagicNumber) == true, "HasOpenPosition() returns true after a matching trade is opened");

      // Cleanup
      CloseAllPositions();
      Assert(HasOpenPosition(g_pos, _Symbol, InpMagicNumber) == false, "HasOpenPosition() returns false after the trade is closed");
   }
   else
   {
      Print("[ERROR] Failed to open test trade. Skipping matching trade tests.");
   }

   // Test 3: Simulate Magic Number Mismatch
   // Change magic number to something else for the trade execution
   g_trade.SetExpertMagicNumber(999999);

   if(g_trade.Buy(minLot, _Symbol, ask, 0.0, 0.0, "Test Mismatch Trade"))
   {
      // HasOpenPosition checks against InpMagicNumber (202500)
      // The open trade has magic number 999999
      Assert(HasOpenPosition(g_pos, _Symbol, InpMagicNumber) == false, "HasOpenPosition() ignores trades with non-matching Magic Numbers");

      // Cleanup
      CloseAllPositions();
   }
   else
   {
      Print("[ERROR] Failed to open mismatch test trade. Skipping mismatch tests.");
   }

   // Restore original magic number
   g_trade.SetExpertMagicNumber(InpMagicNumber);

   Print("=== Test Run Complete: ", tests_passed, "/", tests_run, " Passed ===");
}
//+------------------------------------------------------------------+
