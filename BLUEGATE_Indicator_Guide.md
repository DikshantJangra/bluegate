# BLUEGATE AI — Indicator Installation & Usage Guide

## Installation

1. Open MT5
2. Click **File → Open Data Folder**
3. Navigate to **MQL5 → Indicators**
4. Paste `BLUEGATE_Indicator.ex5` into that folder
5. Go back to MT5 → **Navigator panel** (Ctrl+N) → right-click Indicators → **Refresh**
6. You'll see `BLUEGATE_Indicator` appear under Indicators

---

## Attaching to Chart

1. Open the chart you want (recommended: **EURUSD H1**)
2. Double-click `BLUEGATE_Indicator` in the Navigator to attach it
3. In the settings dialog, use these values:

| Parameter | Value |
|-----------|-------|
| Strategy Filter | ALL |
| Trading Mode | SWING |
| Min Signal Strength | 2 |
| Alerts Enabled | true |
| HTF Timeframe | MN1 (Monthly) |
| Signal Prefix | BG_ |

4. Click **OK**

---

## What You Will See

- **Signal arrows** on the chart when an SMC or Breaker Block setup forms
- **Alert popups** in MT5 when a new signal fires
- **Push notifications** on MT5 mobile (if configured in MT5 settings)

Signals fire on **bar close only** — no repainting. On a fresh chart you will not see immediate activity; signals appear as new bars close and setups form.

---

## Supported Pairs

Works on all timeframes and pairs. Recommended:

- **Forex**: EURUSD, GBPUSD, USDJPY, XAUUSD — H1 timeframe
- **Synthetics (Deriv)**: Vol10, StepIndex, Boom1000 — M5 or M15

---

## Signal Strength Guide

| Strength | Meaning |
|----------|---------|
| 1 | Low confidence — avoid trading |
| 2 | Medium — tradeable with confirmation |
| 3 | High confidence — strongest setups only |

Setting **MinStrength=2** gives the best balance of frequency and quality.

---

## Checking Active Signals

To see the current signal values at any time:
- MT5 → **Tools → Global Variables** (F3)
- Filter by `BG_` prefix
- You'll see Entry, SL, TP1, TP2, TP3 values live