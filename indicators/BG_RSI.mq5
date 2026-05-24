//+------------------------------------------------------------------+
//| BG_RSI.mq5 — BLUEGATE Styled RSI Sub-Window                     |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.00"
#property indicator_separate_window
#property indicator_buffers 1
#property indicator_plots   1

#property indicator_label1  "RSI"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrCyan
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

#property indicator_level1     30
#property indicator_level2     70
#property indicator_levelcolor clrDimGray
#property indicator_levelstyle STYLE_DOT
#property indicator_levelwidth 1

#property indicator_minimum 0
#property indicator_maximum 100

input int InpPeriod = 14;

double g_buf[];
int    g_handle;

int OnInit()
{
   SetIndexBuffer(0, g_buf, INDICATOR_DATA);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   g_handle = iRSI(_Symbol, Period(), InpPeriod, PRICE_CLOSE);
   if(g_handle == INVALID_HANDLE) return INIT_FAILED;
   ChartSetInteger(0, CHART_SHOW_GRID, false);
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) { IndicatorRelease(g_handle); }

int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[],
                const double &high[], const double &low[], const double &close[],
                const long &tick_volume[], const long &volume[], const int &spread[])
{
   int toCopy = rates_total - prev_calculated + 1;
   if(CopyBuffer(g_handle, 0, 0, toCopy, g_buf) < 0) return prev_calculated;
   return rates_total;
}
