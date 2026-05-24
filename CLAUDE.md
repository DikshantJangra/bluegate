# BLUEGATE AI — Project Instructions

## Karpathy Guidelines

### 1. Think Before Coding
- State assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them — don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

### 2. Simplicity First
- No features beyond what was asked.
- No abstractions for single-use code.
- No error handling for impossible scenarios.
- If 200 lines could be 50, rewrite it.

### 3. Surgical Changes
- Touch only what you must.
- Don't refactor things that aren't broken.
- Match existing MQL5 style and naming conventions.
- Every changed line must trace directly to the request.

### 4. Goal-Driven Execution
- Define success criteria before writing code.
- For multi-step tasks, state a brief plan with verification steps.
- Loop until verified — don't claim done without checking.

---

## Build & Deploy Workflow

**Sync is automatic** — `compile.sh` rsyncs the entire project (`core/`, `experts/`, `sets/`, etc.) to the MT5 Wine directory (`MQL5/Experts/BLUEGATE/`) every run. After any code change, just run `bash compile.sh` to push files — no manual copy-paste needed.

**Compile must be done inside MT5** — headless `metaeditor64.exe` via Wine does not produce `.ex5` output without the terminal running. After syncing, open MT5 → MetaEditor (F4) → open `BLUEGATE_EA.mq5` → F7 to compile.

**Backtest runs via terminal** — after `.ex5` is produced: `bash backtest.sh GBPUSD`. The ini file (`configs/BLUEGATE_GBPUSD.ini`) `Inputs=` line overrides the `.set` file — keep both in sync when changing parameters.

---

## Speed Hacks

**Reuse aggressively** — every module built for EURUSD works for all 18 pairs. Only the SET file changes per pair.

**Fix errors fast** — when MT5 compile errors appear, paste error text directly to Claude. Don't try to fix manually.

**Don't optimize yet** — run default settings first to confirm logic works. Optimize only after base logic is confirmed profitable.

**Synthetics are fastest to test** — Vol 10 and Step Index on Deriv have clean structure. Use them to validate logic quickly before Forex.

---

## Architecture Rules

- Indicator does ALL analysis. EA does ZERO analysis.
- Communication between Indicator and EA is exclusively via MT5 GlobalVariables (BG_Signal_ID, BG_Signal_Type, BG_Entry, BG_SL, BG_TP1, BG_TP2, BG_TP3, BG_Strength, BG_Strategy, BG_Mode).
- Each module in `core/` must compile independently before being included in the Indicator.
- No repainting — all signals fired on bar close (bar[1]), never bar[0].

## File Structure
```
BLUEGATE/
├── core/          — Shared .mqh modules (one class per file)
├── indicators/    — BLUEGATE_Indicator.mq5
├── experts/       — BLUEGATE_EA.mq5
├── sets/          — .set files per pair
└── reports/       — Backtest .html reports
```

## Pair Universe (Section A)
EURUSD, GBPUSD, USDJPY, USDCHF, AUDUSD, NZDUSD, USDCAD, EURJPY, GBPJPY,
XAUUSD, XAGUSD, US30, NAS100, SP500, Vol10, Vol25, Step Index, Boom 1000
