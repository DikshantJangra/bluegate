# BLUEGATE AI

An advanced, high-performance algorithmic trading suite for MetaTrader 5 (MT5), designed for precision, execution efficiency, and robustness across multiple currency pairs, synthetics, and indices.

## 🚀 Architecture Overview

BLUEGATE AI implements a decoupled, signal-driven architecture to maximize execution speed and maintainability:

1. **Indicator-Driven Analysis**: The indicator (`BLUEGATE_Indicator.mq5`) performs all technical analysis, market structure tracking, and signal generation. It processes all indicators and market states on the close of each bar (`bar[1]`) to prevent repainting.
2. **Execution Agent (EA)**: The expert advisor (`BLUEGATE_EA.mq5`) performs zero technical analysis. It is purely an execution and trade management agent that listens to global signal states.
3. **Decoupled Communication**: Communication between the Indicator and the EA is strictly handled via MetaTrader 5 `GlobalVariables` for near-zero latency:
   - `BG_Signal_ID`
   - `BG_Signal_Type`
   - `BG_Entry`, `BG_SL`, `BG_TP1`, `BG_TP2`, `BG_TP3`
   - `BG_Strength`, `BG_Strategy`, `BG_Mode`

## 📁 Repository Structure

```
BLUEGATE/
├── core/          — Independent, modular MQL5 classes (.mqh)
├── experts/       — Execution agents and expert advisors (BLUEGATE_EA.mq5)
├── indicators/    — Signal generation and analysis indicators (BLUEGATE_Indicator.mq5)
├── sets/          — Optimized configuration preset files (.set) per asset class
└── reports/       — Backtesting reports and performance logs
```

## 🛠️ Core Modules (`core/`)

- **SwingStructure**: Advanced swing high/swing low detection for market structure parsing.
- **MSS**: Market Structure Shift validation and confirmation.
- **FVG**: Fair Value Gap tracking, mitigation, and verification.
- **LiquiditySweep**: Smart Money Sweep identifier for high-probability liquidity grabs.
- **BreakerBlock**: Identification and management of breaker blocks.
- **CandleFilter**: Trend filters and noise reduction algorithms.

## 🌐 Supported Asset Classes & Pair Universe

Fully optimized presets (`.set` files) are provided in the `/sets` directory for major pairs, indices, and synthetics:
- **Forex**: EURUSD, GBPUSD, USDJPY, USDCHF, AUDUSD, NZDUSD, USDCAD, EURJPY, GBPJPY
- **Metals**: XAUUSD, XAGUSD
- **Indices**: US30, NAS100, SP500
- **Synthetics**: Vol10, Vol25, Step Index, Boom 1000, and more.

---
*Developed with a focus on simplicity, execution speed, and rigorous backtesting.*
