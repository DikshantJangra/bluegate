//+------------------------------------------------------------------+
//| BG_Volume.mq5 — BLUEGATE Styled Volume Sub-Window               |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.00"
#property indicator_separate_window
#property indicator_buffers 2
#property indicator_plots   2

#property indicator_label1  "Vol Up"
#property indicator_type1   DRAW_HISTOGRAM
#property indicator_color1  clrLimeGreen
#property indicator_style1  STYLE_SOLID
#property indicator_width1  3

#property indicator_label2  "Vol Down"
#property indicator_type2   DRAW_HISTOGRAM
#property indicator_color2  clrCrimson
#property indicator_style2  STYLE_SOLID
#property indicator_width2  3

double g_bullVol[];
double g_bearVol[];

int OnInit()
{
   SetIndexBuffer(0, g_bullVol, INDICATOR_DATA);
   SetIndexBuffer(1, g_bearVol, INDICATOR_DATA);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   ChartSetInteger(0, CHART_SHOW_GRID, false);
   return INIT_SUCCEEDED;
}

int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[],
                const double &high[], const double &low[], const double &close[],
                const long &tick_volume[], const long &volume[], const int &spread[])
{
   int start = prev_calculated > 0 ? prev_calculated - 1 : 0;
   for(int i = start; i < rates_total; i++)
   {
      if(close[i] >= open[i])
      {
         g_bullVol[i] = (double)tick_volume[i];
         g_bearVol[i] = EMPTY_VALUE;
      }
      else
      {
         g_bearVol[i] = (double)tick_volume[i];
         g_bullVol[i] = EMPTY_VALUE;
      }
   }
   return rates_total;
}
