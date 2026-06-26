//+------------------------------------------------------------------+
//| Dashboard.mqh — BLUEGATE AI Premium Dashboard UI/UX              |
//+------------------------------------------------------------------+
#ifndef BLUEGATE_DASHBOARD_MQH
#define BLUEGATE_DASHBOARD_MQH

#include "LogoPixels.mqh"

// --- Trading Mode Enum ---
enum ENUM_TRADING_MODE
{
   MODE_SWING    = 0,
   MODE_INTRADAY = 1,
   MODE_SCALP    = 2
};

// --- Colors (Carbon Deep Black & Cyan theme) ---
const color BGC_BG      = C'6,6,8';         // Very deep black background
const color BGC_HDR     = C'14,14,18';      // Dark section plates
const color BGC_BORDER  = C'0,90,140';      // Premium cyan/blue borders
const color BGC_DIVIDER = C'24,24,28';      // Section dividers
const color BGC_TEXT    = clrWhite;          // Primary text
const color BGC_LABEL   = C'180,180,190';    // Secondary muted labels
const color BGC_BULL    = C'0,230,118';      // Vibrant Bullish Green
const color BGC_BEAR    = C'255,45,85';      // Vibrant Bearish Red
const color BGC_NEUTRAL = C'142,142,147';    // Neutral Muted Gray
const color BGC_CYAN    = C'0,229,255';      // Vibrant Accent Cyan
const color BGC_GOLD    = C'255,214,0';      // Warning Gold
const color BGC_DIM     = C'84,84,88';       // Dark Muted Gray

const color BGC_TGL_ON_BG  = C'0,120,180';   // Muted cyan for active button
const color BGC_TGL_OFF_BG = C'18,18,22';    // Inactive button background
const color BGC_TGL_OFF_TX = C'142,142,147';  // Inactive button text

const string FNT_MAIN = "Arial";
const string FNT_DATA = "Arial";             // Arial scales 100% reliably in MT5/Wine

const string BGUI_PFX      = "BGUI_";
const string BGUI_BTN_PFX  = "BGUI_BTN_";

// --- Wingdings Icon Codes ---
const string ICON_TREND_UP   = "æ";  // 230: Arrow pointing top-right
const string ICON_TREND_DOWN = "ç";  // 231: Arrow pointing bottom-right
const string ICON_TREND_FLAT = "ä";  // 228: Arrow pointing right (horizontal)
const string ICON_STRUCT     = "ž";  // 158: Zigzag line
const string ICON_BIAS_UP    = "ß";  // 223: Solid triangle pointing up
const string ICON_BIAS_DOWN  = "à";  // 224: Solid triangle pointing down

const string ICON_PAIR       = "l";  // 108: Bullet dot / Globe
const string ICON_DIR        = "è";  // 232: Arrow pointing right
const string ICON_TF         = "¸";  // 184: Clock
const string ICON_STRENGTH   = "Y";  // 89: Star
const string ICON_ENTRY      = "è";  // 232: Arrow pointing right
const string ICON_SL         = "û";  // 251: Invalidation cross
const string ICON_TP         = "ü";  // 252: Target checkmark
const string ICON_SCAN       = "¤";  // 164: Circular radar

struct ActiveSignalData
{
   bool   active;
   bool   isBuy;
   string pair;
   string direction;
   string timeframe;
   int    strength;
   double entry;
   double sl;
   double tp1;
   double tp2;
   double tp3;
   string status;
   bool   setupActive;
};

//+------------------------------------------------------------------+
//| CDashboard Class                                                 |
//+------------------------------------------------------------------+
class CDashboard
{
private:
   int               m_lx, m_ly;
   int               m_lpw, m_lph;
   int               m_logoH, m_modeH, m_msH, m_sigH, m_scanH;
   int               m_hdrH, m_stride, m_pad;
   
   ENUM_TRADING_MODE m_mode;
   ActiveSignalData  m_asd;
   
   string            m_msTrend;
   string            m_msStructure;
   string            m_msHTFBias;
   color             m_msTrendColor;
   color             m_msStructureColor;
   color             m_msHTFBiasColor;
   
   ulong             m_frameCount;
   bool              m_isScanningBlink;

   // --- GUI Helpers ---
   // Strictly delete the object first to bypass MT5 property caching bugs!
   void CRL(const string n, int x, int y, int w, int h, color bg, color bdr)
   {
      ObjectDelete(0, n);
      if(ObjectCreate(0, n, OBJ_RECTANGLE_LABEL, 0, 0, 0))
      {
         ObjectSetInteger(0, n, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
         ObjectSetInteger(0, n, OBJPROP_XDISTANCE,    x);
         ObjectSetInteger(0, n, OBJPROP_YDISTANCE,    y);
         ObjectSetInteger(0, n, OBJPROP_XSIZE,        w);
         ObjectSetInteger(0, n, OBJPROP_YSIZE,        h);
         ObjectSetInteger(0, n, OBJPROP_BGCOLOR,      bg);
         ObjectSetInteger(0, n, OBJPROP_COLOR,        bdr);
         ObjectSetInteger(0, n, OBJPROP_BORDER_COLOR, bdr);
         ObjectSetInteger(0, n, OBJPROP_BORDER_TYPE,  BORDER_FLAT);
         ObjectSetInteger(0, n, OBJPROP_SELECTABLE,   false);
         ObjectSetInteger(0, n, OBJPROP_HIDDEN,       true);
         ObjectSetInteger(0, n, OBJPROP_BACK,         false);
         ObjectSetInteger(0, n, OBJPROP_ZORDER,       0);
      }
   }

   void CLL(const string n, int x, int y, const string txt, color clr,
            int fs, const string font, ENUM_ANCHOR_POINT anch)
   {
      ObjectDelete(0, n);
      if(ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0))
      {
         ObjectSetInteger(0, n, OBJPROP_CORNER,    CORNER_LEFT_UPPER);
         ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
         ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
         ObjectSetString(0, n,  OBJPROP_TEXT,      txt);
         ObjectSetInteger(0, n, OBJPROP_COLOR,     clr);
         ObjectSetInteger(0, n, OBJPROP_FONTSIZE,  fs);
         ObjectSetString(0, n,  OBJPROP_FONT,      font);
         ObjectSetInteger(0, n, OBJPROP_ANCHOR,    anch);
         ObjectSetInteger(0, n, OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0, n, OBJPROP_HIDDEN,    true);
         ObjectSetInteger(0, n, OBJPROP_BACK,      false);
         ObjectSetInteger(0, n, OBJPROP_ZORDER,    1);
      }
   }

   void CBT(const string n, int x, int y, int w, int h, const string txt, color bg, color tc)
   {
      ObjectDelete(0, n);
      if(ObjectCreate(0, n, OBJ_BUTTON, 0, 0, 0))
      {
         ObjectSetInteger(0, n, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
         ObjectSetInteger(0, n, OBJPROP_XDISTANCE,    x);
         ObjectSetInteger(0, n, OBJPROP_YDISTANCE,    y);
         ObjectSetInteger(0, n, OBJPROP_XSIZE,        w);
         ObjectSetInteger(0, n, OBJPROP_YSIZE,        h);
         ObjectSetInteger(0, n, OBJPROP_BGCOLOR,      bg);
         ObjectSetInteger(0, n, OBJPROP_COLOR,        tc);
         ObjectSetString(0, n,  OBJPROP_TEXT,         txt);
         ObjectSetString(0, n,  OBJPROP_FONT,         FNT_MAIN);
         ObjectSetInteger(0, n, OBJPROP_FONTSIZE,     8);
         ObjectSetInteger(0, n, OBJPROP_SELECTABLE,   false);
         ObjectSetInteger(0, n, OBJPROP_HIDDEN,       true);
         ObjectSetInteger(0, n, OBJPROP_ZORDER,       2);
      }
   }

   void ST(const string n, const string txt, color clr)
   {
      ObjectSetString(0, n, OBJPROP_TEXT, txt);
      ObjectSetInteger(0, n, OBJPROP_COLOR, clr);
   }

   void SectionHdr(const string pfx, int y, const string title)
   {
      CRL(pfx+"BG",  m_lx + 4, y,        m_lpw - 8, m_hdrH, BGC_HDR, BGC_DIVIDER);
      CLL(pfx+"TX",  m_lx + m_lpw / 2, y+m_hdrH/2-6, title, BGC_CYAN, 8, FNT_MAIN, ANCHOR_CENTER);
      CRL(pfx+"DIV", m_lx + 4, y+m_hdrH, m_lpw - 8, 1, BGC_DIVIDER, BGC_DIVIDER);
   }

   void BuildPanel()
   {
      // --- Spacing and dimension calculations ---
      m_logoH  = 86;  // Native 46x46 image fits beautifully in 56x56 logo box inside 86px header
      m_modeH  = 34;
      m_stride = 36;  // Spacious row stride
      m_hdrH   = 26;
      int gap  = 10;  // Spacious spacing gap between panels

      m_msH    = m_hdrH + 1 + 3 * m_stride + 12;
      m_sigH   = m_hdrH + 1 + 9 * m_stride + 12;
      m_scanH  = 96;  // Taller scanning panel to match the spaciousness

      m_lph = m_logoH + gap + m_modeH + gap + m_msH + gap + m_sigH + gap + m_scanH;

      int mode0 = m_ly + m_logoH + gap;
      int ms0   = mode0 + m_modeH + gap;
      int sig0  = ms0 + m_msH + gap;
      int scan0 = sig0 + m_sigH + gap;

      // Outer panel container
      CRL(BGUI_PFX+"PBG", m_lx, m_ly, m_lpw, m_lph, BGC_BG, BGC_BORDER);

      // ================= LOGO HEADER =================
      {
         CRL(BGUI_PFX+"LGOBG",  m_lx, m_ly, m_lpw, m_logoH, BGC_HDR, BGC_DIVIDER);
         CRL(BGUI_PFX+"LGOACC", m_lx, m_ly, m_lpw, 2, BGC_CYAN, BGC_CYAN);
         CRL(BGUI_PFX+"LGODIV", m_lx, m_ly+m_logoH-1, m_lpw, 1, BGC_DIVIDER, BGC_DIVIDER);

         int ix = m_lx + m_pad;
         int iy = m_ly + (m_logoH - 56) / 2; // Center 56x56 box vertically

         // Fallback logo shape (56x56)
         CRL(BGUI_PFX+"LOGOBOX", ix, iy, 56, 56, C'6,16,32', BGC_CYAN);
         CLL(BGUI_PFX+"LOGOTXT", ix+28, iy+28-6, "BG", C'215,228,242', 14, FNT_MAIN, ANCHOR_CENTER);

         // Embedded resource bitmap (46x46 native resolution, centered inside the 56x56 box)
         ResourceCreate("::BGLOGOIMG", BGLOGO_PIX, 46, 46, 0, 0, 46, COLOR_FORMAT_ARGB_NORMALIZE);
         string imgN = BGUI_PFX+"LOGOIMG";
         if(ObjectFind(0, imgN) < 0) ObjectCreate(0, imgN, OBJ_BITMAP_LABEL, 0, 0, 0);
         ObjectSetInteger(0, imgN, OBJPROP_CORNER,    CORNER_LEFT_UPPER);
         ObjectSetInteger(0, imgN, OBJPROP_XDISTANCE, ix + 5);
         ObjectSetInteger(0, imgN, OBJPROP_YDISTANCE, iy + 5);
         ObjectSetInteger(0, imgN, OBJPROP_XSIZE,     46);
         ObjectSetInteger(0, imgN, OBJPROP_YSIZE,     46);
         ObjectSetString(0,  imgN, OBJPROP_BMPFILE,   "::BGLOGOIMG");
         ObjectSetInteger(0, imgN, OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0, imgN, OBJPROP_HIDDEN,    true);
         ObjectSetInteger(0, imgN, OBJPROP_ZORDER,    2);

         int tx = ix + 56 + 14; // Start text further right
         CLL(BGUI_PFX+"LGOTITLE", tx, m_ly + 20, "BLUEGATE AI", BGC_CYAN, 12, FNT_MAIN, ANCHOR_LEFT_UPPER);
         
         // Clean, compact symbol text placed underneath title - NO overlapping, NO badge clutter
         CLL(BGUI_PFX+"LGOSUB", tx, m_ly + 46, _Symbol, BGC_LABEL, 8, FNT_MAIN, ANCHOR_LEFT_UPPER);
      }

      // ================= MODE SELECTOR (Wider Buttons inside 340px container) =================
      {
         CRL(BGUI_PFX+"MODEBG", m_lx, mode0, m_lpw, m_modeH, BGC_HDR, BGC_DIVIDER);
         int bwScalp = 88, bwIntra = 120, bwSwing = 88, bh = 22;
         int totW = bwScalp + bwIntra + bwSwing + 2 * 10;
         int tx = m_lx + (m_lpw - totW) / 2;
         int ty = mode0 + (m_modeH - bh) / 2;

         CBT(BGUI_BTN_PFX+"SCALP",    tx,                           ty, bwScalp, bh, "SCALP",    BGC_TGL_OFF_BG, BGC_TGL_OFF_TX);
         CBT(BGUI_BTN_PFX+"INTRADAY", tx + bwScalp + 10,            ty, bwIntra, bh, "INTRADAY", BGC_TGL_OFF_BG, BGC_TGL_OFF_TX);
         CBT(BGUI_BTN_PFX+"SWING",    tx + bwScalp + bwIntra + 20,  ty, bwSwing, bh, "SWING",    BGC_TGL_OFF_BG, BGC_TGL_OFF_TX);
         
         UpdateModeButtons();
      }

      // ================= MARKET STRUCTURE =================
      {
         SectionHdr(BGUI_PFX+"MS_", ms0, "MARKET STRUCTURE");
         int y0 = ms0 + m_hdrH + 1 + 10;
         string keys[3] = {"TREND", "STRUCTURE", "HTF BIAS"};
         string icons[3] = {ICON_TREND_FLAT, ICON_STRUCT, ICON_BIAS_UP};
         color rowDivColor = C'28,32,40';

         for(int i = 0; i < 3; i++)
         {
            int ry = y0 + i * m_stride;
            
            // Icon (Generous horizontal spacing with 24px left margin)
            CLL(BGUI_PFX+"MSI"+IntegerToString(i), m_lx + 24, ry + 8, icons[i], BGC_DIM, 10, "Wingdings", ANCHOR_LEFT_UPPER);
            // Key Label (Shifted right to X = m_lx + 52)
            CLL(BGUI_PFX+"MSK"+IntegerToString(i), m_lx + 52, ry + 8, keys[i], BGC_LABEL, 9, FNT_MAIN, ANCHOR_LEFT_UPPER);
            // Value (Shifted left to m_lx + m_lpw - 24)
            CLL(BGUI_PFX+"MSV"+IntegerToString(i), m_lx + m_lpw - 24, ry + 8, "--", BGC_DIM, 9, FNT_DATA, ANCHOR_RIGHT_UPPER);
            
            // Divider line under row (aligned with left/right padding)
            CRL(BGUI_PFX+"MSDIV"+IntegerToString(i), m_lx + 24, ry + m_stride - 1, m_lpw - 48, 1, rowDivColor, rowDivColor);
         }
      }

      // ================= ACTIVE SIGNAL =================
      {
         SectionHdr(BGUI_PFX+"AS_", sig0, "ACTIVE SIGNAL TABLE");
         int y0 = sig0 + m_hdrH + 1 + 10;
         string keys[9] = {"PAIR", "DIRECTION", "TIME FRAME", "STRENGTH", "ENTRY", "STOP LOSS", "TP1", "TP2", "TP3"};
         string icons[9] = {ICON_PAIR, ICON_DIR, ICON_TF, ICON_STRENGTH, ICON_ENTRY, ICON_SL, ICON_TP, ICON_TP, ICON_TP};
         color rowDivColor = C'28,32,40';

         for(int i = 0; i < 9; i++)
         {
            int ry = y0 + i * m_stride;
            
            // Icon
            color ic = (keys[i] == "STOP LOSS") ? BGC_BEAR : ((keys[i] == "ENTRY") ? BGC_CYAN : ((StringFind(keys[i], "TP") == 0) ? BGC_BULL : BGC_DIM));
            CLL(BGUI_PFX+"ASI"+IntegerToString(i), m_lx + 24, ry + 8, icons[i], ic, 10, "Wingdings", ANCHOR_LEFT_UPPER);
            // Key Label (Shifted right to X = m_lx + 52)
            CLL(BGUI_PFX+"ASK"+IntegerToString(i), m_lx + 52, ry + 8, keys[i], BGC_LABEL, 9, FNT_MAIN, ANCHOR_LEFT_UPPER);
            // Value (Shifted left to m_lx + m_lpw - 24)
            CLL(BGUI_PFX+"ASV"+IntegerToString(i), m_lx + m_lpw - 24, ry + 8, "--", BGC_DIM, 9, FNT_DATA, ANCHOR_RIGHT_UPPER);
            
            // Divider line under row (aligned with left/right padding)
            CRL(BGUI_PFX+"ASDIV"+IntegerToString(i), m_lx + 24, ry + m_stride - 1, m_lpw - 48, 1, rowDivColor, rowDivColor);
         }
      }

      // ================= SCANNING STATUS (Wrapped Two Lines Layout with Airy Spacing) =================
      {
         CRL(BGUI_PFX+"SCANBG", m_lx, scan0, m_lpw, m_scanH, BGC_HDR, BGC_DIVIDER);
         CRL(BGUI_PFX+"SCANACC", m_lx, scan0 + m_scanH - 2, m_lpw, 2, BGC_CYAN, BGC_CYAN);
         
         // Left-aligned radar icon centered vertically (size 16 to avoid horizontal overlap, at ix = m_lx + 24)
         int iy = scan0 + (m_scanH - 20) / 2;
         CLL(BGUI_PFX+"SCANICON", m_lx + 24, iy, ICON_SCAN, BGC_CYAN, 16, "Wingdings", ANCHOR_LEFT_UPPER);
         
         // Shifted text columns starting at m_lx + 64 to ensure proper gap and zero overlap
         CLL(BGUI_PFX+"SCANLBL", m_lx + 64, scan0 + 18, "SCANNING.......", BGC_CYAN, 8, FNT_MAIN, ANCHOR_LEFT_UPPER);
         // Wrapped Status line 1
         CLL(BGUI_PFX+"SCANMSG", m_lx + 64, scan0 + 40, "SEARCHING FOR HIGH", BGC_NEUTRAL, 8, FNT_MAIN, ANCHOR_LEFT_UPPER);
         // Wrapped Status line 2
         CLL(BGUI_PFX+"SCANMSG2", m_lx + 64, scan0 + 58, "PROBABILITY SETUP", BGC_NEUTRAL, 8, FNT_MAIN, ANCHOR_LEFT_UPPER);
      }
   }

public:
   CDashboard()
   {
      m_lx     = 10;
      m_ly     = 45;
      m_lpw    = 360;
      m_lph    = 0;
      
      m_hdrH   = 26;
      m_stride = 36;
      m_pad    = 24;

      
      m_mode   = MODE_INTRADAY;
      
      m_msTrend          = "--";
      m_msStructure      = "--";
      m_msHTFBias        = "--";
      m_msTrendColor     = BGC_DIM;
      m_msStructureColor = BGC_DIM;
      m_msHTFBiasColor   = BGC_DIM;
      
      m_frameCount      = 0;
      m_isScanningBlink = false;
      
      ZeroMemory(m_asd);
   }

   void Init()
   {
      ChartSetInteger(0, CHART_FOREGROUND, false);
      Cleanup(); // Strictly clean up any old indicator components to prevent overlapping!
      BuildPanel();
      ChartRedraw(0);
   }

   // --- Getters ---
   ENUM_TRADING_MODE GetMode() const { return m_mode; }
   void SetMode(ENUM_TRADING_MODE mode) { m_mode = mode; UpdateModeButtons(); }

   // --- Dummy Visibility Methods to Keep Indicator Unchanged ---
   bool IsOBVisible()    const { return true; }
   bool IsFVGVisible()   const { return true; }
   bool IsLiqVisible()   const { return true; }
   bool IsSweepVisible() const { return true; }
   bool IsPDVisible()    const { return true; }
   void UpdateMatrix()   { }
   void ClearZones()     { }
   void UpdateZoneTracker() { }
   void RegisterZone(const string t, double p, const string s, datetime dt, bool b) { }

   // --- Animation & Timer Tick (Blinds, Pulses) ---
   bool Tick()
   {
      m_frameCount++;
      
      if(m_frameCount % 25 == 0)
      {
         m_isScanningBlink = !m_isScanningBlink;
         color blinkColor  = m_isScanningBlink ? BGC_CYAN : BGC_DIM;
         
         if(!m_asd.active && !m_asd.setupActive)
         {
            ST(BGUI_PFX+"SCANMSG", "SEARCHING FOR HIGH", BGC_NEUTRAL);
            ST(BGUI_PFX+"SCANMSG2", "PROBABILITY SETUP", BGC_NEUTRAL);
            ObjectSetInteger(0, BGUI_PFX+"SCANICON", OBJPROP_COLOR, blinkColor);
         }
         else if(m_asd.setupActive)
         {
            ST(BGUI_PFX+"SCANMSG", "AWAITING RETEST", BGC_GOLD);
            ST(BGUI_PFX+"SCANMSG2", "SETUP...", blinkColor);
            ObjectSetInteger(0, BGUI_PFX+"SCANICON", OBJPROP_COLOR, BGC_GOLD);
         }
         else
         {
            ST(BGUI_PFX+"SCANMSG", "SIGNAL ACTIVE", BGC_CYAN);
            ST(BGUI_PFX+"SCANMSG2", "TRADING MODE", blinkColor);
            ObjectSetInteger(0, BGUI_PFX+"SCANICON", OBJPROP_COLOR, m_asd.isBuy ? BGC_BULL : BGC_BEAR);
         }
         ChartRedraw(0);
      }
      return true;
   }

   // --- Handle Mode Button Click ---
   bool OnToggleClick(const string objName)
   {
      if(StringFind(objName, BGUI_BTN_PFX) == 0)
      {
         ENUM_TRADING_MODE prevMode = m_mode;
         if(objName == BGUI_BTN_PFX+"SCALP")    m_mode = MODE_SCALP;
         if(objName == BGUI_BTN_PFX+"INTRADAY") m_mode = MODE_INTRADAY;
         if(objName == BGUI_BTN_PFX+"SWING")    m_mode = MODE_SWING;
         
         if(m_mode != prevMode)
         {
            UpdateModeButtons();
            ChartRedraw(0);
            return true; // Mode changed! Recalculate!
         }
      }
      return false;
   }

   void UpdateModeButtons()
   {
      color activeBg = BGC_TGL_ON_BG;
      color activeTx = clrWhite;
      
      ObjectSetInteger(0, BGUI_BTN_PFX+"SCALP",    OBJPROP_BGCOLOR, (m_mode == MODE_SCALP)    ? activeBg : BGC_TGL_OFF_BG);
      ObjectSetInteger(0, BGUI_BTN_PFX+"SCALP",    OBJPROP_COLOR,   (m_mode == MODE_SCALP)    ? activeTx : BGC_TGL_OFF_TX);
      ObjectSetInteger(0, BGUI_BTN_PFX+"SCALP",    OBJPROP_STATE,   (m_mode == MODE_SCALP));
      
      ObjectSetInteger(0, BGUI_BTN_PFX+"INTRADAY", OBJPROP_BGCOLOR, (m_mode == MODE_INTRADAY) ? activeBg : BGC_TGL_OFF_BG);
      ObjectSetInteger(0, BGUI_BTN_PFX+"INTRADAY", OBJPROP_COLOR,   (m_mode == MODE_INTRADAY) ? activeTx : BGC_TGL_OFF_TX);
      ObjectSetInteger(0, BGUI_BTN_PFX+"INTRADAY", OBJPROP_STATE,   (m_mode == MODE_INTRADAY));
      
      ObjectSetInteger(0, BGUI_BTN_PFX+"SWING",    OBJPROP_BGCOLOR, (m_mode == MODE_SWING)    ? activeBg : BGC_TGL_OFF_BG);
      ObjectSetInteger(0, BGUI_BTN_PFX+"SWING",    OBJPROP_COLOR,   (m_mode == MODE_SWING)    ? activeTx : BGC_TGL_OFF_TX);
      ObjectSetInteger(0, BGUI_BTN_PFX+"SWING",    OBJPROP_STATE,   (m_mode == MODE_SWING));
   }

   // --- Update Market Structure ---
   void UpdateStructure(bool isHH, bool isLL, bool bosUp, bool bosDown,
                        bool htfBullish, double premium, double discount,
                        double eq, double atr, double spreadPips)
   {
      // FIX 2: Score-based trend — avoids false BULLISH when both isHH+isLL are true (expanding range)
      // isHH=price made higher high than prior swing high | isLL=price made lower low than prior swing low
      string trendIcon = ICON_TREND_FLAT;
      if(bosUp)
      {
         // Break of structure upward is the strongest bullish signal
         m_msTrend = "BULLISH"; m_msTrendColor = BGC_BULL; trendIcon = ICON_TREND_UP;
      }
      else if(bosDown)
      {
         m_msTrend = "BEARISH"; m_msTrendColor = BGC_BEAR; trendIcon = ICON_TREND_DOWN;
      }
      else if(isHH && !isLL)
      {
         // Clear bullish: higher high, no lower low
         m_msTrend = "BULLISH"; m_msTrendColor = BGC_BULL; trendIcon = ICON_TREND_UP;
      }
      else if(isLL && !isHH)
      {
         // Clear bearish: lower low, no higher high
         m_msTrend = "BEARISH"; m_msTrendColor = BGC_BEAR; trendIcon = ICON_TREND_DOWN;
      }
      else if(isHH && isLL)
      {
         // Expanding range (both HH and LL) — use HTF bias as tiebreaker
         if(htfBullish)     { m_msTrend = "BULLISH"; m_msTrendColor = BGC_BULL; trendIcon = ICON_TREND_UP; }
         else               { m_msTrend = "BEARISH"; m_msTrendColor = BGC_BEAR; trendIcon = ICON_TREND_DOWN; }
      }
      else
      {
         // Neither HH nor LL — pure range
         m_msTrend = "RANGING"; m_msTrendColor = BGC_NEUTRAL; trendIcon = ICON_TREND_FLAT;
      }

      // Structure calculation
      if(bosUp)              { m_msStructure = "BOS UP";   m_msStructureColor = BGC_BULL; }
      else if(bosDown)       { m_msStructure = "BOS DOWN"; m_msStructureColor = BGC_BEAR; }
      else if(isHH && !isLL) { m_msStructure = "HH / HL"; m_msStructureColor = BGC_BULL; }
      else if(isLL && !isHH) { m_msStructure = "LH / LL"; m_msStructureColor = BGC_BEAR; }
      else if(isHH && isLL)  { m_msStructure = "EXPAND";  m_msStructureColor = BGC_NEUTRAL; }
      else                   { m_msStructure = "Range";   m_msStructureColor = BGC_NEUTRAL; }

      // HTF Bias
      m_msHTFBias      = htfBullish ? "LONG" : "SHORT";
      m_msHTFBiasColor = htfBullish ? BGC_BULL : BGC_BEAR;
      string biasIcon  = htfBullish ? ICON_BIAS_UP : ICON_BIAS_DOWN;

      // Update UI elements
      ST(BGUI_PFX+"MSV0", m_msTrend,     m_msTrendColor);
      ST(BGUI_PFX+"MSV1", m_msStructure, m_msStructureColor);
      ST(BGUI_PFX+"MSV2", m_msHTFBias,   m_msHTFBiasColor);
      
      // Update icons color and Wingdings symbol shape dynamically!
      ST(BGUI_PFX+"MSI0", trendIcon, m_msTrendColor);
      ST(BGUI_PFX+"MSI1", ICON_STRUCT, m_msStructureColor);
      ST(BGUI_PFX+"MSI2", biasIcon, m_msHTFBiasColor);

      ChartRedraw(0);
   }

   // --- Update Active Signal ---
   void UpdateSignal(bool signal, bool isBuy, double entry, double sl,
                     double tp1, double tp2, double tp3, int strength, 
                     const string strategy, bool setupActive, const string tfStr = "")
   {
      m_asd.active      = signal;
      m_asd.isBuy       = isBuy;
      m_asd.entry       = entry;
      m_asd.sl          = sl;
      m_asd.tp1         = tp1;
      m_asd.tp2         = tp2;
      m_asd.tp3         = tp3;
      m_asd.strength    = strength;
      m_asd.setupActive = setupActive;
      
      int dig = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
      color bdr = signal ? (isBuy ? BGC_BULL : BGC_BEAR) : (setupActive ? BGC_GOLD : BGC_BORDER);
      ObjectSetInteger(0, BGUI_PFX+"PBG", OBJPROP_BORDER_COLOR, bdr);

      if(signal)
      {
         color valColor = isBuy ? BGC_BULL : BGC_BEAR;
         
         ST(BGUI_PFX+"ASV0", _Symbol, BGC_TEXT);
         ST(BGUI_PFX+"ASV1", isBuy ? "BUY LONG" : "SELL SHORT", valColor);
         ST(BGUI_PFX+"ASV2", tfStr != "" ? tfStr : "H1", BGC_CYAN);
         
         // Signal Strength stars (e.g. ★★★★★)
         string stars = "";
         if(strength >= 3) stars = "★★★★★";
         else if(strength == 2) stars = "★★★☆☆";
         else stars = "★☆☆☆☆";
         ST(BGUI_PFX+"ASV3", stars, valColor);
         
         ST(BGUI_PFX+"ASV4", DoubleToString(entry, dig), BGC_TEXT);
         ST(BGUI_PFX+"ASV5", DoubleToString(sl, dig), BGC_BEAR);
         ST(BGUI_PFX+"ASV6", DoubleToString(tp1, dig), BGC_BULL);
         ST(BGUI_PFX+"ASV7", DoubleToString(tp2, dig), BGC_BULL);
         ST(BGUI_PFX+"ASV8", DoubleToString(tp3, dig), BGC_BULL);
         
         ST(BGUI_PFX+"SCANLBL", "ACTIVE SIGNAL FOUND", BGC_CYAN);
         ST(BGUI_PFX+"SCANMSG", "STRATEGY: " + strategy, BGC_TEXT);
         ST(BGUI_PFX+"SCANMSG2", "DIRECTION: " + (isBuy ? "BUY LONG" : "SELL SHORT"), valColor);
      }
      else if(setupActive)
      {
         color valColor = isBuy ? BGC_BULL : BGC_BEAR;
         
         ST(BGUI_PFX+"ASV0", _Symbol, BGC_TEXT);
         ST(BGUI_PFX+"ASV1", isBuy ? "BUY BIAS" : "SELL BIAS", valColor);
         ST(BGUI_PFX+"ASV2", tfStr != "" ? tfStr : "H1", BGC_CYAN);
         ST(BGUI_PFX+"ASV3", "AWAITING RETEST", BGC_GOLD);
         ST(BGUI_PFX+"ASV4", DoubleToString(entry, dig), BGC_TEXT);
         ST(BGUI_PFX+"ASV5", DoubleToString(sl, dig), BGC_BEAR);
         ST(BGUI_PFX+"ASV6", "--", BGC_DIM);
         ST(BGUI_PFX+"ASV7", "--", BGC_DIM);
         ST(BGUI_PFX+"ASV8", "--", BGC_DIM);
         
         ST(BGUI_PFX+"SCANLBL", "PENDING SETUP DETECTED", BGC_GOLD);
         ST(BGUI_PFX+"SCANMSG", "AWAITING RETEST", BGC_GOLD);
         ST(BGUI_PFX+"SCANMSG2", "SETUP...", BGC_NEUTRAL);
      }
      else
      {
         for(int i = 0; i < 9; i++)
         {
            ST(BGUI_PFX+"ASV"+IntegerToString(i), "--", BGC_DIM);
         }
         ST(BGUI_PFX+"SCANLBL", "SCANNING.......", BGC_CYAN);
         ST(BGUI_PFX+"SCANMSG", "SEARCHING FOR HIGH", BGC_NEUTRAL);
         ST(BGUI_PFX+"SCANMSG2", "PROBABILITY SETUP", BGC_NEUTRAL);
      }
      ChartRedraw(0);
   }

   // Overloaded UpdateSignal for backward compatibility with 9-parameter calls (from EA/Backtest)
   void UpdateSignal(bool signal, bool isBuy, double entry, double sl,
                     double tp1, double tp2, const string strategy, bool setupActive,
                     const string tfStr = "")
   {
      double d = MathAbs(entry - sl);
      double tp3 = isBuy ? entry + d * 3.0 : entry - d * 3.0; // Assume 1:3 RR as default for tp3
      UpdateSignal(signal, isBuy, entry, sl, tp1, tp2, tp3, 2, strategy, setupActive, tfStr);
   }

   void Cleanup()
   {
      ObjectsDeleteAll(0, BGUI_PFX);
      ObjectsDeleteAll(0, BGUI_BTN_PFX);
      ObjectDelete(0, BGUI_PFX+"SCANMSG2"); // Strictly delete the secondary scanning line object as well
   }
};

#endif
