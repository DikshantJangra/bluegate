#include "core/LiquiditySweep.mqh"

int OnInit()
{
   CLiquiditySweep sweep;
   sweep.Init(Symbol(), PERIOD_H1);

   ulong start = GetMicrosecondCount();
   for(int i = 0; i < 1000; i++)
   {
      sweep.ScanLevels(100);
   }
   ulong end = GetMicrosecondCount();

   Print("Time taken: ", end - start, " microseconds");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) {}
void OnTick() {}
