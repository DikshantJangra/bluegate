//+------------------------------------------------------------------+
//|                                              PositionManager.mqh |
//|                                      Copyright 2024, BLUEGATE AI |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.00"

#include <Trade\PositionInfo.mqh>
#include <Trade\OrderInfo.mqh>

//+------------------------------------------------------------------+
//| Checks if there is an open position for the symbol and magic     |
//+------------------------------------------------------------------+
bool HasOpenPosition(CPositionInfo& pos_info, string symbol, int magic_number)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(pos_info.SelectByIndex(i))
         if(pos_info.Symbol() == symbol && pos_info.Magic() == magic_number)
            return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//| Checks if there is a pending order for the symbol and magic      |
//+------------------------------------------------------------------+
bool HasPendingOrder(COrderInfo& order_info, string symbol, int magic_number)
{
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      if(order_info.SelectByIndex(i))
         if(order_info.Symbol() == symbol && order_info.Magic() == magic_number)
            return true;
   }
   return false;
}
//+------------------------------------------------------------------+
