#!/usr/bin/env bash
# Generates one tester .ini per .set file into configs/
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
SETS_DIR="$PROJECT_DIR/sets"
CONFIGS_DIR="$PROJECT_DIR/configs"
mkdir -p "$CONFIGS_DIR"

# Backtest date range — adjust as needed
FROM_DATE="2024.01.01"
TO_DATE="2025.12.31"
DEPOSIT=10000
LEVERAGE=100
PERIOD=H1
MODEL=1   # 1-minute OHLC (reliable for OHLC-based strategies)

symbol_for() {
  case "$1" in
    BLUEGATE_Vol10)    echo "Volatility 10 Index" ;;
    BLUEGATE_Vol25)    echo "Volatility 25 Index" ;;
    BLUEGATE_Vol50)    echo "Volatility 50 Index" ;;
    BLUEGATE_Vol75)    echo "Volatility 75 Index" ;;
    BLUEGATE_Vol90)    echo "Volatility 90 Index" ;;
    BLUEGATE_Vol100)   echo "Volatility 100 Index" ;;
    BLUEGATE_Vol30_1S) echo "Volatility 30 (1s) Index" ;;
    BLUEGATE_StepIndex) echo "Step Index" ;;
    BLUEGATE_Boom1000) echo "Boom 1000 Index" ;;
    BLUEGATE_US30)     echo "US30" ;;
    BLUEGATE_NAS100)   echo "NAS100" ;;
    BLUEGATE_SP500)    echo "SP500" ;;
    *)                 echo "${1#BLUEGATE_}" ;;
  esac
}

for setfile in "$SETS_DIR"/BLUEGATE_*.set; do
  stem=$(basename "$setfile" .set)
  symbol=$(symbol_for "$stem")
  outfile="$CONFIGS_DIR/${stem}.ini"

  win_report="C:\\Program Files\\MetaTrader 5\\reports\\${stem}_backtest"

  # Build Inputs= line from .set file (|| separated key=value pairs, MT5 tester format)
  inputs_line=$(grep -v '^\s*$' "$setfile" | awk '{a[NR]=$0} END {for(i=1;i<=NR;i++) printf "%s%s",(i>1?"||":""),a[i]}')

  cat > "$outfile" <<EOF
[Tester]
Expert=BLUEGATE\\experts\\BLUEGATE_EA.ex5
Symbol=${symbol}
Period=${PERIOD}
Deposit=${DEPOSIT}
Currency=USD
Leverage=${LEVERAGE}
Model=${MODEL}
ExecutionMode=0
FromDate=${FROM_DATE}
ToDate=${TO_DATE}
Report=${win_report}
UseCloud=0
Optimization=0
ShutdownTerminal=1
Inputs=${inputs_line}
EOF
  echo "  $outfile"
done

echo "--- Generated $(ls "$CONFIGS_DIR"/*.ini | wc -l | tr -d ' ') configs ---"
