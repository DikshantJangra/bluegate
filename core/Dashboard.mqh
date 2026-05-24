//+------------------------------------------------------------------+
//| Dashboard.mqh  — BLUEGATE v2.0 Institutional Light Dashboard     |
//| Left : Trend Matrix   — CORNER_LEFT_UPPER                        |
//| Right: Market Structure + Active Signal — CORNER_RIGHT_UPPER     |
//| Top  : Toggle Bar     — below logo                               |
//| Bot-R: Zone Tracker   — below signal panel                       |
//+------------------------------------------------------------------+

// ── Light Theme Colour Palette ──────────────────────────────────────
const color BGC_BG      = clrWhiteSmoke;          // Panel background
const color BGC_HDR     = C'240,240,245';          // Header bar
const color BGC_ROWALT  = C'245,245,250';          // Alternating row
const color BGC_BORDER  = clrSilver;               // Panel borders
const color BGC_DIV     = clrSilver;               // Dividers
const color BGC_TEXT    = clrBlack;                 // Primary text
const color BGC_KEY     = C'50,50,60';             // Key labels
const color BGC_DIM     = clrDimGray;               // Dimmed text
const color BGC_LIME    = clrSeaGreen;              // Bullish
const color BGC_CRIMSON = clrFireBrick;             // Bearish
const color BGC_GOLD    = clrDarkGoldenrod;         // Liquidity / accents
const color BGC_NEUTRAL = clrDimGray;               // Neutral/flat
const color BGC_BLUE    = C'70,130,180';            // FVG accent
const color BGC_LAVEN   = C'140,120,180';           // Breaker accent

// Toggle button states
const color BGC_BTN_ON  = C'55,55,75';              // Active toggle bg
const color BGC_BTN_OFF = C'225,225,235';            // Inactive toggle bg
const color BGC_BTN_TXT_ON  = clrWhite;             // Active toggle text
const color BGC_BTN_TXT_OFF = C'140,140,155';        // Inactive toggle text

const string BGUI_PFX = "BGUI_";

// ── Watch-list & timeframes ────────────────────────────────────────
const string          BG_PAIRS[14]  = {"EURUSD","GBPUSD","USDJPY","USDCHF","AUDUSD",
                                        "NZDUSD","USDCAD","EURJPY","GBPJPY","XAUUSD",
                                        "XAGUSD","US30","NAS100","SP500"};
const ENUM_TIMEFRAMES BG_TFS[4]     = {PERIOD_M15,PERIOD_H1,PERIOD_H4,PERIOD_D1};
const string          BG_TFLBL[4]   = {"M15","H1","H4","D1"};

const string BG_SKNMS[6] = {"PAIR","DIR","ENTRY","SL","TP1","TP2"};
const string BG_SKLBL[6] = {"PAIR:","DIRECTION:","ENTRY:","STOP LOSS:","TP 1:","TP 2:"};

// ── Toggle button names ────────────────────────────────────────────
#define BG_TOGGLE_COUNT 5
const string BG_TOGGLE_NAMES[BG_TOGGLE_COUNT]  = {"OB","FVG","LIQ","SWEEP","P/D"};
const string BG_TOGGLE_PFX = "BGUI_TGL_";

// ── Zone Tracker ───────────────────────────────────────────────────
#define BG_MAX_ZONES 8

struct ZoneEntry
{
   string   type;       // "FVG", "OB", "BB", "LIQ"
   double   price;
   string   status;     // "OPEN", "ACTIVE", "TRIGGERED", "SWEPT", "FILLED"
   datetime time;
   bool     isBullish;
};

// ── Market Structure data ──────────────────────────────────────────
struct MarketStructureData
{
   string trend;        // "Bullish ▲" or "Bearish ▼"
   string structure;    // "HH · HL" or "LH · LL"
   string lastBOS;      // "Bullish" or "Bearish" or "None"
   string bias;         // "Long" or "Short" or "Neutral"
   double premium;
   double discount;
   double equilibrium;
   double atr;
   double spread;
   color  trendColor;
   color  structColor;
   color  bosColor;
   color  biasColor;
};

//+------------------------------------------------------------------+
class CDashboard
{
private:
   // ── Left panel (Trend Matrix) geometry — CORNER_LEFT_UPPER ──────
   int m_lx,  m_ly;    // origin
   int m_lpw;           // panel width
   int m_col0w;         // PAIR column width
   int m_colw;          // per-TF column width
   int m_rowh;          // data row height
   int m_hdrh;          // header height
   int m_lmh;           // matrix total height

   // ── Right panel (Market Structure + Signal) — CORNER_RIGHT_UPPER
   int m_rx,  m_ry;
   int m_rpw, m_rph;
   int m_kx;
   int m_vx;

   // ── Toggle state ────────────────────────────────────────────────
   bool m_toggles[BG_TOGGLE_COUNT];   // OB, FVG, LIQ, SWEEP, P/D

   // ── Zone tracker ───────────────────────────────────────────────
   ZoneEntry m_zones[BG_MAX_ZONES];
   int       m_zoneCount;

   // ── Market structure cache ─────────────────────────────────────
   MarketStructureData m_msd;

   // ── Object factories ──────────────────────────────────────────
   void CRL(const string n,int x,int y,int w,int h,color bg,color bdr,
            ENUM_BASE_CORNER cor=CORNER_LEFT_UPPER)
   {
      if(ObjectFind(0,n)<0) ObjectCreate(0,n,OBJ_RECTANGLE_LABEL,0,0,0);
      ObjectSetInteger(0,n,OBJPROP_CORNER,      cor);
      ObjectSetInteger(0,n,OBJPROP_XDISTANCE,   x);
      ObjectSetInteger(0,n,OBJPROP_YDISTANCE,   y);
      ObjectSetInteger(0,n,OBJPROP_XSIZE,       w);
      ObjectSetInteger(0,n,OBJPROP_YSIZE,       h);
      ObjectSetInteger(0,n,OBJPROP_BGCOLOR,     bg);
      ObjectSetInteger(0,n,OBJPROP_COLOR,       bdr);
      ObjectSetInteger(0,n,OBJPROP_BORDER_COLOR,bdr);
      ObjectSetInteger(0,n,OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0,n,OBJPROP_SELECTABLE,  false);
      ObjectSetInteger(0,n,OBJPROP_HIDDEN,      true);
      ObjectSetInteger(0,n,OBJPROP_BACK,        false);
      ObjectSetInteger(0,n,OBJPROP_ZORDER,      0);
   }

   void CLL(const string n,int x,int y,const string txt,color clr,int fs,
            const string font,ENUM_ANCHOR_POINT anch,ENUM_BASE_CORNER cor=CORNER_LEFT_UPPER)
   {
      if(ObjectFind(0,n)<0) ObjectCreate(0,n,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,n,OBJPROP_CORNER,    cor);
      ObjectSetInteger(0,n,OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0,n,OBJPROP_YDISTANCE, y);
      ObjectSetString(0, n,OBJPROP_TEXT,      txt);
      ObjectSetInteger(0,n,OBJPROP_COLOR,     clr);
      ObjectSetInteger(0,n,OBJPROP_FONTSIZE,  fs);
      ObjectSetString(0, n,OBJPROP_FONT,      font);
      ObjectSetInteger(0,n,OBJPROP_ANCHOR,    anch);
      ObjectSetInteger(0,n,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,n,OBJPROP_HIDDEN,    true);
      ObjectSetInteger(0,n,OBJPROP_BACK,      false);
      ObjectSetInteger(0,n,OBJPROP_ZORDER,    1);
   }

   void CBT(const string n,int x,int y,int w,int h,const string txt,
            color bg,color txtClr,const string font,int fs,
            ENUM_BASE_CORNER cor=CORNER_LEFT_UPPER)
   {
      if(ObjectFind(0,n)<0) ObjectCreate(0,n,OBJ_BUTTON,0,0,0);
      ObjectSetInteger(0,n,OBJPROP_CORNER,      cor);
      ObjectSetInteger(0,n,OBJPROP_XDISTANCE,   x);
      ObjectSetInteger(0,n,OBJPROP_YDISTANCE,   y);
      ObjectSetInteger(0,n,OBJPROP_XSIZE,       w);
      ObjectSetInteger(0,n,OBJPROP_YSIZE,       h);
      ObjectSetInteger(0,n,OBJPROP_BGCOLOR,     bg);
      ObjectSetInteger(0,n,OBJPROP_COLOR,       txtClr);
      ObjectSetString(0, n,OBJPROP_TEXT,        txt);
      ObjectSetString(0, n,OBJPROP_FONT,       font);
      ObjectSetInteger(0,n,OBJPROP_FONTSIZE,    fs);
      ObjectSetInteger(0,n,OBJPROP_SELECTABLE,  false);
      ObjectSetInteger(0,n,OBJPROP_HIDDEN,      true);
      ObjectSetInteger(0,n,OBJPROP_ZORDER,      10);
      ObjectSetInteger(0,n,OBJPROP_BORDER_COLOR,BGC_BORDER);
   }

   void ST(const string n,const string txt,color clr)
   {
      ObjectSetString(0, n,OBJPROP_TEXT,  txt);
      ObjectSetInteger(0,n,OBJPROP_COLOR, clr);
   }

   string Dir(const string sym,ENUM_TIMEFRAMES tf,color &c)
   {
      double c1=iClose(sym,tf,1), c2=iClose(sym,tf,2);
      if(c1==0||c2==0){c=BGC_DIM;       return ShortToString(0x25AC);}
      if(c1>c2)       {c=BGC_LIME;      return ShortToString(0x25B2);}
      if(c1<c2)       {c=BGC_CRIMSON;   return ShortToString(0x25BC);}
      c=BGC_NEUTRAL;                     return ShortToString(0x25AC);
   }

   // ── Build Trend Matrix (LEFT panel, CORNER_LEFT_UPPER) ───────
   void BuildMatrix()
   {
      int sy = m_ly;
      CRL(BGUI_PFX+"MBG",  m_lx,sy,m_lpw,m_lmh, BGC_BG, BGC_BORDER);
      CRL(BGUI_PFX+"MHDR", m_lx,sy,m_lpw,m_hdrh, BGC_HDR,BGC_BORDER);
      CLL(BGUI_PFX+"MHTXT",m_lx+10,sy+7,"TREND MATRIX",clrMidnightBlue,10,
          "Segoe UI",ANCHOR_LEFT_UPPER);
      CRL(BGUI_PFX+"MDIV", m_lx,sy+m_hdrh,m_lpw,1,BGC_DIV,BGC_DIV);

      int cy = sy+m_hdrh+2;
      CLL(BGUI_PFX+"MCHP",m_lx,cy+8,"PAIR",BGC_KEY,8,"Segoe UI",ANCHOR_LEFT_UPPER);
      for(int t=0;t<4;t++)
      {
         int cx = m_lx+m_col0w+t*m_colw;
         CLL(BGUI_PFX+"MCHT"+IntegerToString(t),cx,cy+8,
             BG_TFLBL[t],BGC_KEY,8,"Segoe UI",ANCHOR_UPPER);
      }
      CRL(BGUI_PFX+"MCDIV",m_lx,cy+m_rowh,m_lpw,1,BGC_DIV,BGC_DIV);

      for(int r=0;r<14;r++)
      {
         int ry = cy+m_rowh+2+r*m_rowh;
         string rs = IntegerToString(r);
         color rb = (r%2==0)?BGC_BG:BGC_ROWALT;
         CRL(BGUI_PFX+"MRB"+rs,m_lx,ry,m_lpw,m_rowh,rb,rb);
         CLL(BGUI_PFX+"MRP"+rs,m_lx,ry+13,BG_PAIRS[r],BGC_TEXT,8,"Segoe UI",ANCHOR_LEFT_UPPER);
         for(int t=0;t<4;t++)
         {
            int cx = m_lx+m_col0w+t*m_colw;
            CLL(BGUI_PFX+"MRC"+rs+"_"+IntegerToString(t),cx,ry+13,
                ShortToString(0x25AC),BGC_DIM,9,"Segoe UI",ANCHOR_UPPER);
         }
      }
      CRL(BGUI_PFX+"MDIV_BTM", m_lx+10, sy+m_lmh-15, m_lpw-20, 1, clrGainsboro, clrGainsboro);
   }

   // ── Build Toggle Bar (bottom of right panel) ─────────────────
   void BuildToggleBar()
   {
      ENUM_BASE_CORNER RC = CORNER_RIGHT_UPPER;
      int ty = m_ry + m_rph - 40;
      int bw = 40;
      int gap = 8;
      int tx = m_rx + (m_rpw - (5*bw + 4*gap))/2;

      for(int i=0; i<BG_TOGGLE_COUNT; i++)
      {
         string name = BG_TOGGLE_PFX + IntegerToString(i);
         bool on = m_toggles[i];
         CBT(name, tx + i*(bw+gap), ty, bw, 20,
             BG_TOGGLE_NAMES[i],
             on ? clrLightGray : clrWhiteSmoke,
             on ? clrBlack : clrDimGray,
             "Segoe UI", 8, RC);
         ObjectSetInteger(0, name, OBJPROP_STATE, on);
         ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, on ? clrDarkGray : clrSilver);
      }
   }

   // ── Build Market Structure + Signal Panel (RIGHT) ────────────
   void BuildSignal()
   {
      ENUM_BASE_CORNER RC = CORNER_RIGHT_UPPER;

      // Total right panel height: header + 9 structure rows + divider + 6 signal rows + status
      int structRows = 9;
      int structH = m_hdrh + 1 + structRows * 20 + 8;
      int signalH = m_hdrh + 1 + 6*22 + 26;
      m_rph = structH + 4 + signalH + 70;

      // Main background
      CRL(BGUI_PFX+"SBG", m_rx, m_ry, m_rpw, m_rph, BGC_BG, BGC_BORDER, RC);

      // ── Market Structure section ──────────────────────────────
      CRL(BGUI_PFX+"MSHDR", m_rx, m_ry, m_rpw, m_hdrh, BGC_HDR, BGC_BORDER, RC);
      int hcx = m_rx + m_rpw/2;
      CLL(BGUI_PFX+"MSHTXT", hcx, m_ry+7, "MARKET STRUCTURE", clrMidnightBlue, 10,
          "Segoe UI", ANCHOR_UPPER, RC);
      CRL(BGUI_PFX+"MSDIV", m_rx, m_ry+m_hdrh, m_rpw, 1, BGC_DIV, BGC_DIV, RC);

      string msKeys[9]   = {"Trend","Structure","Last BOS","Bias",
                             "Premium","Discount","Equilibrium","ATR(14)","Spread"};
      int msy = m_ry + m_hdrh + 6;
      for(int i=0; i<9; i++)
      {
         int ry = msy + i*20;
         CLL(BGUI_PFX+"MSK"+IntegerToString(i), m_kx, ry,
             msKeys[i], BGC_KEY, 8, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
         CLL(BGUI_PFX+"MSV"+IntegerToString(i), m_vx, ry,
             "—", BGC_DIM, 9, "Segoe UI", ANCHOR_LEFT_UPPER, RC);
      }

      // ── Signal section ────────────────────────────────────────
      int sigTop = m_ry + structH + 4;
      CRL(BGUI_PFX+"SSHDR", m_rx, sigTop, m_rpw, m_hdrh, BGC_HDR, BGC_BORDER, RC);
      CLL(BGUI_PFX+"SHTXT", hcx, sigTop+7, "ACTIVE SIGNAL", clrMidnightBlue, 10,
          "Segoe UI", ANCHOR_UPPER, RC);
      CRL(BGUI_PFX+"SDIV", m_rx, sigTop+m_hdrh, m_rpw, 1, BGC_DIV, BGC_DIV, RC);

      int ky = sigTop + m_hdrh + 10;
      for(int i=0; i<6; i++)
      {
         int ry = ky + i*22;
         CLL(BGUI_PFX+"SKL"+IntegerToString(i), m_kx, ry,
             BG_SKLBL[i], BGC_KEY, 8, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
         CLL(BGUI_PFX+"SVL"+BG_SKNMS[i], m_vx, ry,
             "—", BGC_DIM, 9, "Segoe UI", ANCHOR_LEFT_UPPER, RC);
      }

      // Status pill
      int spy = ky + 6*22 + 4;
      CRL(BGUI_PFX+"SSTATBG", m_rx+6, spy, m_rpw-12, 18, BGC_HDR, BGC_DIV, RC);
      CLL(BGUI_PFX+"SVLSTAT", m_rx+m_rpw/2, spy+9,
          "SCANNING ...", BGC_DIM, 8, "Segoe UI", ANCHOR_CENTER, RC);

      int divY = spy + 18 + 10;
      CRL(BGUI_PFX+"SDIV2", m_rx+10, divY, m_rpw-20, 1, clrGainsboro, clrGainsboro, RC);
   }

   // ── Build Zone Tracker (below right panel) ───────────────────
   void BuildZoneTracker()
   {
      ENUM_BASE_CORNER RC = CORNER_RIGHT_UPPER;
      int ztTop = m_ry + m_rph + 8;
      int ztW   = m_rpw;
      int ztRowH = 18;
      int ztH   = m_hdrh + 1 + BG_MAX_ZONES * ztRowH + 4;

      CRL(BGUI_PFX+"ZTBG", m_rx, ztTop, ztW, ztH, BGC_BG, BGC_BORDER, RC);
      CRL(BGUI_PFX+"ZTHDR", m_rx, ztTop, ztW, m_hdrh, BGC_HDR, BGC_BORDER, RC);
      int hcx2 = m_rx + ztW/2;
      CLL(BGUI_PFX+"ZTHTXT", hcx2, ztTop+7, "ACTIVE ZONES", clrMidnightBlue, 9,
          "Segoe UI", ANCHOR_UPPER, RC);

      // Column headers
      int colY = ztTop + m_hdrh + 2;
      CLL(BGUI_PFX+"ZTC0", m_rx+ztW-8,  colY, "TYPE",   BGC_KEY, 7, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
      CLL(BGUI_PFX+"ZTC1", m_rx+ztW-55, colY, "PRICE",  BGC_KEY, 7, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
      CLL(BGUI_PFX+"ZTC2", m_rx+ztW-120,colY, "STATUS", BGC_KEY, 7, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
      CLL(BGUI_PFX+"ZTC3", m_rx+ztW-180,colY, "TIME",   BGC_KEY, 7, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);

      // Zone rows (pre-create empty labels)
      for(int i=0; i<BG_MAX_ZONES; i++)
      {
         string rs = IntegerToString(i);
         int ry = colY + 14 + i*ztRowH;
         // Alternating row bg
         color rb = (i%2==0) ? BGC_BG : BGC_ROWALT;
         CRL(BGUI_PFX+"ZTRB"+rs, m_rx, ry-2, ztW, ztRowH, rb, rb, RC);
         CLL(BGUI_PFX+"ZTR0"+rs, m_rx+ztW-8,   ry, "—", BGC_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
         CLL(BGUI_PFX+"ZTR1"+rs, m_rx+ztW-55,  ry, "—", BGC_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
         CLL(BGUI_PFX+"ZTR2"+rs, m_rx+ztW-120, ry, "—", BGC_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
         CLL(BGUI_PFX+"ZTR3"+rs, m_rx+ztW-180, ry, "—", BGC_DIM, 7, "Segoe UI", ANCHOR_RIGHT_UPPER, RC);
      }
   }

public:
   CDashboard()
   {
      // Left panel
      m_lx=20; m_ly=50;
      m_col0w=80; m_colw=40;
      m_lpw   = m_col0w + m_colw*4 + 4;   // 244px
      m_rowh  = 36; m_hdrh = 30;
      m_lmh   = m_hdrh+1 + m_rowh+2 + m_rowh*14 + 20;

      // Right panel — distances from chart RIGHT edge
      m_rx=10; m_ry=50;
      m_rpw=270;
      m_rph=0; // computed in BuildSignal
      m_kx=160; m_vx=150;

      // All toggles ON by default
      for(int i=0; i<BG_TOGGLE_COUNT; i++)
         m_toggles[i] = true;

      m_zoneCount = 0;

      // Init market structure
      m_msd.trend      = "—";
      m_msd.structure  = "—";
      m_msd.lastBOS    = "—";
      m_msd.bias       = "—";
      m_msd.premium    = 0;
      m_msd.discount   = 0;
      m_msd.equilibrium= 0;
      m_msd.atr        = 0;
      m_msd.spread     = 0;
      m_msd.trendColor = BGC_DIM;
      m_msd.structColor= BGC_DIM;
      m_msd.bosColor   = BGC_DIM;
      m_msd.biasColor  = BGC_DIM;
   }

   void Init()
   {
      ChartSetInteger(0, CHART_FOREGROUND, false);
      BuildMatrix();
      BuildToggleBar();
      BuildSignal();
      BuildZoneTracker();
      ChartRedraw(0);
   }

   // ── Toggle System ────────────────────────────────────────────
   void OnToggleClick(const string objName)
   {
      // Check if clicked object is one of our toggle buttons
      for(int i=0; i<BG_TOGGLE_COUNT; i++)
      {
         string name = BG_TOGGLE_PFX + IntegerToString(i);
         if(objName == name)
         {
             m_toggles[i] = !m_toggles[i];
             bool on = m_toggles[i];
             ObjectSetInteger(0, name, OBJPROP_BGCOLOR, on ? clrLightGray : clrWhiteSmoke);
             ObjectSetInteger(0, name, OBJPROP_COLOR,   on ? clrBlack : clrDimGray);
             ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, on ? clrDarkGray : clrSilver);
             ObjectSetInteger(0, name, OBJPROP_STATE, on);

            // Show/hide associated objects
            ApplyToggleVisibility(i, on);
            ChartRedraw(0);
            return;
         }
      }
   }

   void ApplyToggleVisibility(int toggleIdx, bool visible)
   {
      // Toggle indices: 0=OB, 1=FVG, 2=LIQ, 3=SWEEP, 4=P/D
      string prefixes[];
      int cnt = 0;

      switch(toggleIdx)
      {
         case 0: // OB — Breaker Blocks
            ArrayResize(prefixes, 1);
            prefixes[0] = "BG_BB_";
            cnt = 1;
            break;
         case 1: // FVG
            ArrayResize(prefixes, 1);
            prefixes[0] = "BG_FVG_";
            cnt = 1;
            break;
         case 2: // LIQ — Liquidity levels + forecasts
            ArrayResize(prefixes, 2);
            prefixes[0] = "BG_LIQ_";
            prefixes[1] = "BG_LQFC_";
            cnt = 2;
            break;
         case 3: // SWEEP — Sweep lines + arrows
            ArrayResize(prefixes, 2);
            prefixes[0] = "BG_LQSW_";
            prefixes[1] = "BG_ARW_";
            cnt = 2;
            break;
         case 4: // P/D — Premium/Discount
            ArrayResize(prefixes, 1);
            prefixes[0] = "BG_PD_";
            cnt = 1;
            break;
      }

      for(int p=0; p<cnt; p++)
      {
         int total = ObjectsTotal(0, 0, -1);
         for(int i=total-1; i>=0; i--)
         {
            string name = ObjectName(0, i);
            if(StringFind(name, prefixes[p]) == 0)
               ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, visible ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS);
         }
      }
   }

   // Query methods for toggle state
   bool IsOBVisible()    const { return m_toggles[0]; }
   bool IsFVGVisible()   const { return m_toggles[1]; }
   bool IsLiqVisible()   const { return m_toggles[2]; }
   bool IsSweepVisible() const { return m_toggles[3]; }
   bool IsPDVisible()    const { return m_toggles[4]; }

   // ── Trend Matrix Update ──────────────────────────────────────
   void UpdateMatrix()
   {
      for(int r=0;r<14;r++)
      {
         string rs=IntegerToString(r);
         for(int t=0;t<4;t++)
         {
            color c;
            string lbl=Dir(BG_PAIRS[r],BG_TFS[t],c);
            ST(BGUI_PFX+"MRC"+rs+"_"+IntegerToString(t),lbl,c);
         }
      }
   }

   // ── Market Structure Update ──────────────────────────────────
   void UpdateStructure(bool isHH, bool isLL, bool bosUp, bool bosDown,
                        bool htfBullish, double premium, double discount,
                        double eq, double atr, double spreadPips)
   {
      // Trend
      if(isHH && !isLL)      { m_msd.trend = "Bullish "+ShortToString(0x25B2); m_msd.trendColor = BGC_LIME; }
      else if(isLL && !isHH) { m_msd.trend = "Bearish "+ShortToString(0x25BC); m_msd.trendColor = BGC_CRIMSON; }
      else                   { m_msd.trend = "Ranging "+ShortToString(0x25AC); m_msd.trendColor = BGC_NEUTRAL; }

      // Structure
      if(isHH)        { m_msd.structure = "HH "+ShortToString(0x00B7)+" HL"; m_msd.structColor = BGC_LIME; }
      else if(isLL)   { m_msd.structure = "LH "+ShortToString(0x00B7)+" LL"; m_msd.structColor = BGC_CRIMSON; }
      else            { m_msd.structure = "—"; m_msd.structColor = BGC_DIM; }

      // Last BOS
      if(bosUp)       { m_msd.lastBOS = "Bullish"; m_msd.bosColor = BGC_LIME; }
      else if(bosDown){ m_msd.lastBOS = "Bearish"; m_msd.bosColor = BGC_CRIMSON; }
      else            { m_msd.lastBOS = "None";    m_msd.bosColor = BGC_DIM; }

      // Bias
      if(htfBullish)  { m_msd.bias = "Long";    m_msd.biasColor = BGC_LIME; }
      else            { m_msd.bias = "Short";   m_msd.biasColor = BGC_CRIMSON; }

      m_msd.premium     = premium;
      m_msd.discount    = discount;
      m_msd.equilibrium = eq;
      m_msd.atr         = atr;
      m_msd.spread      = spreadPips;

      // Write to labels
      int dig = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
      ST(BGUI_PFX+"MSV0", m_msd.trend,                                    m_msd.trendColor);
      ST(BGUI_PFX+"MSV1", m_msd.structure,                                m_msd.structColor);
      ST(BGUI_PFX+"MSV2", m_msd.lastBOS,                                  m_msd.bosColor);
      ST(BGUI_PFX+"MSV3", m_msd.bias,                                     m_msd.biasColor);
      ST(BGUI_PFX+"MSV4", premium>0 ? DoubleToString(premium,dig)+"+" : "—",  BGC_CRIMSON);
      ST(BGUI_PFX+"MSV5", discount>0 ? DoubleToString(discount,dig)+"-" : "—", BGC_LIME);
      ST(BGUI_PFX+"MSV6", eq>0 ? DoubleToString(eq,dig) : "—",            BGC_GOLD);
      ST(BGUI_PFX+"MSV7", atr>0 ? DoubleToString(atr,dig) : "—",         BGC_TEXT);
      ST(BGUI_PFX+"MSV8", DoubleToString(spreadPips,1)+" pip",            BGC_DIM);
   }

   // ── Signal Panel Update ──────────────────────────────────────
   void UpdateSignal(bool signal,bool isBuy,double entry,double sl,
                     double tp1,double tp2,const string strategy,bool setupActive)
   {
      string up=ShortToString(0x25B2), dn=ShortToString(0x25BC);
      double pt=SymbolInfoDouble(_Symbol,SYMBOL_POINT)*10;

      color bdr = signal?(isBuy?BGC_LIME:BGC_CRIMSON):BGC_BORDER;
      ObjectSetInteger(0,BGUI_PFX+"SBG",OBJPROP_BORDER_COLOR,bdr);

      if(signal)
      {
         color dc   = isBuy?BGC_LIME:BGC_CRIMSON;
         int   slP  = (int)MathRound(MathAbs(entry-sl) /pt);
         int   tp1P = (int)MathRound(MathAbs(tp1-entry)/pt);
         int   tp2P = (int)MathRound(MathAbs(tp2-entry)/pt);

         ST(BGUI_PFX+"SVLPAIR",  _Symbol,                                           BGC_TEXT);
         ST(BGUI_PFX+"SVLDIR",   (isBuy?"BUY LIMIT  ":"SELL LIMIT ")+(isBuy?up:dn), dc);
         ST(BGUI_PFX+"SVLENTRY", StringFormat("%.5f",entry),                         BGC_TEXT);
         ST(BGUI_PFX+"SVLSL",    StringFormat("%.5f  [%d pip]",sl,slP),              BGC_CRIMSON);
         ST(BGUI_PFX+"SVLTP1",   StringFormat("%.5f  [+%d pip]",tp1,tp1P),           BGC_LIME);
         ST(BGUI_PFX+"SVLTP2",   StringFormat("%.5f  [+%d pip]",tp2,tp2P),           BGC_LIME);
         ST(BGUI_PFX+"SVLSTAT",  "SIGNAL ACTIVE",                                    dc);
         ObjectSetInteger(0,BGUI_PFX+"SSTATBG",OBJPROP_BGCOLOR,isBuy?C'220,245,220':C'245,220,220');
      }
      else if(setupActive)
      {
         color dc = isBuy?BGC_LIME:BGC_CRIMSON;
         ST(BGUI_PFX+"SVLPAIR",  _Symbol,                                        BGC_TEXT);
         ST(BGUI_PFX+"SVLDIR",   isBuy?("BUY BIAS  "+up):("SELL BIAS "+dn),      dc);
         ST(BGUI_PFX+"SVLENTRY", StringFormat("%.5f",entry),                      BGC_TEXT);
         ST(BGUI_PFX+"SVLSL",    StringFormat("%.5f",sl),                         BGC_CRIMSON);
         ST(BGUI_PFX+"SVLTP1",   "—",                                             BGC_DIM);
         ST(BGUI_PFX+"SVLTP2",   "—",                                             BGC_DIM);
         ST(BGUI_PFX+"SVLSTAT",  "AWAITING RETEST ...",                           BGC_GOLD);
         ObjectSetInteger(0,BGUI_PFX+"SSTATBG",OBJPROP_BGCOLOR,C'250,240,220');
      }
      else
      {
         for(int i=0;i<6;i++) ST(BGUI_PFX+"SVL"+BG_SKNMS[i],"—",BGC_DIM);
         ST(BGUI_PFX+"SVLSTAT","SCANNING ...",BGC_DIM);
         ObjectSetInteger(0,BGUI_PFX+"SSTATBG",OBJPROP_BGCOLOR,BGC_HDR);
      }
      ChartRedraw(0);
   }

   // ── Zone Tracker ─────────────────────────────────────────────
   void RegisterZone(const string type, double price, const string status,
                     datetime zoneTime, bool isBullish)
   {
      // Prevent duplicates (same type + close price)
      double tol = SymbolInfoDouble(_Symbol, SYMBOL_POINT) * 50;
      for(int i=0; i<m_zoneCount; i++)
      {
         if(m_zones[i].type == type && MathAbs(m_zones[i].price - price) < tol)
         {
            m_zones[i].status    = status;
            m_zones[i].time      = zoneTime;
            m_zones[i].isBullish = isBullish;
            return;
         }
      }

      // Add new zone
      if(m_zoneCount < BG_MAX_ZONES)
      {
         m_zones[m_zoneCount].type      = type;
         m_zones[m_zoneCount].price     = price;
         m_zones[m_zoneCount].status    = status;
         m_zones[m_zoneCount].time      = zoneTime;
         m_zones[m_zoneCount].isBullish = isBullish;
         m_zoneCount++;
      }
      else
      {
         // Shift oldest out
         for(int i=0; i<BG_MAX_ZONES-1; i++)
            m_zones[i] = m_zones[i+1];
         m_zones[BG_MAX_ZONES-1].type      = type;
         m_zones[BG_MAX_ZONES-1].price     = price;
         m_zones[BG_MAX_ZONES-1].status    = status;
         m_zones[BG_MAX_ZONES-1].time      = zoneTime;
         m_zones[BG_MAX_ZONES-1].isBullish = isBullish;
      }
   }

   void UpdateZoneStatus(const string type, double price, const string newStatus)
   {
      double tol = SymbolInfoDouble(_Symbol, SYMBOL_POINT) * 50;
      for(int i=0; i<m_zoneCount; i++)
      {
         if(m_zones[i].type == type && MathAbs(m_zones[i].price - price) < tol)
         {
            m_zones[i].status = newStatus;
            return;
         }
      }
   }

   void UpdateZoneTracker()
   {
      // Update counter in header
      ST(BGUI_PFX+"ZTHTXT", "ACTIVE ZONES  ["+IntegerToString(m_zoneCount)+"]", BGC_KEY);

      int dig = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

      for(int i=0; i<BG_MAX_ZONES; i++)
      {
         string rs = IntegerToString(i);
         if(i < m_zoneCount)
         {
            // Type color
            color typeClr = BGC_DIM;
            if(m_zones[i].type == "FVG")  typeClr = BGC_BLUE;
            if(m_zones[i].type == "OB")   typeClr = BGC_GOLD;
            if(m_zones[i].type == "BB")   typeClr = BGC_LAVEN;
            if(m_zones[i].type == "LIQ")  typeClr = BGC_GOLD;

            // Status color
            color statClr = BGC_DIM;
            if(m_zones[i].status == "ACTIVE" || m_zones[i].status == "OPEN") statClr = BGC_LIME;
            if(m_zones[i].status == "TRIGGERED") statClr = BGC_GOLD;
            if(m_zones[i].status == "SWEPT" || m_zones[i].status == "FILLED") statClr = BGC_DIM;

            // Direction indicator
            string typeStr = m_zones[i].type + (m_zones[i].isBullish ? " "+ShortToString(0x25B2) : " "+ShortToString(0x25BC));

            ST(BGUI_PFX+"ZTR0"+rs, typeStr,                               typeClr);
            ST(BGUI_PFX+"ZTR1"+rs, DoubleToString(m_zones[i].price, dig), BGC_TEXT);
            ST(BGUI_PFX+"ZTR2"+rs, m_zones[i].status,                     statClr);

            MqlDateTime dt;
            TimeToStruct(m_zones[i].time, dt);
            ST(BGUI_PFX+"ZTR3"+rs, StringFormat("%02d:%02d",dt.hour,dt.min), BGC_DIM);
         }
         else
         {
            ST(BGUI_PFX+"ZTR0"+rs, "—", BGC_DIM);
            ST(BGUI_PFX+"ZTR1"+rs, "—", BGC_DIM);
            ST(BGUI_PFX+"ZTR2"+rs, "—", BGC_DIM);
            ST(BGUI_PFX+"ZTR3"+rs, "—", BGC_DIM);
         }
      }
   }

   void ClearZones()
   {
      m_zoneCount = 0;
   }

   void Cleanup() { ObjectsDeleteAll(0,BGUI_PFX); ObjectsDeleteAll(0,BG_TOGGLE_PFX); }
};
