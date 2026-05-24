#!/usr/bin/env bash
# Runs all backtest configs sequentially, saves .htm reports
set -euo pipefail

WINE="/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine"
export WINEPREFIX="/Users/dikshantjangra/Library/Application Support/net.metaquotes.wine.metatrader5"
TERMINAL="C:\\Program Files\\MetaTrader 5\\terminal64.exe"

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIGS_DIR="$PROJECT_DIR/configs"
REPORTS_DIR="$PROJECT_DIR/reports"
mkdir -p "$REPORTS_DIR"

TESTER_BASE="$WINEPREFIX/drive_c/Program Files/MetaTrader 5/Tester"

# MT5 always loads this cached .set file — we overwrite it per pair before each run
MT5_PROFILE_SET="$WINEPREFIX/drive_c/Program Files/MetaTrader 5/MQL5/Profiles/Tester/BLUEGATE_EA.set"

# Optionally filter to a single pair: ./backtest.sh EURUSD
FILTER="${1:-}"

total=0
done_count=0

for ini in "$CONFIGS_DIR"/BLUEGATE_*.ini; do
  stem=$(basename "$ini" .ini)
  [[ -n "$FILTER" && "$stem" != *"$FILTER"* ]] && continue

  win_ini="Z:${ini//\//\\}"
  total=$((total + 1))

  echo "--- [$total] $stem ---"

  # Overwrite MT5's cached parameter file with per-pair values (UTF-16LE with BOM)
  setfile="$PROJECT_DIR/sets/${stem}.set"
  if [[ -f "$setfile" ]]; then
    python3 - "$setfile" "$MT5_PROFILE_SET" <<'PYEOF'
import sys, io
src, dst = sys.argv[1], sys.argv[2]
lines = [l.rstrip() for l in open(src) if l.strip() and not l.startswith(';')]
if not any(l.startswith('InpSignalPrefix') for l in lines):
    lines.append('InpSignalPrefix=BG_')
content = '\r\n'.join(lines) + '\r\n'
with open(dst, 'wb') as f:
    f.write(b'\xff\xfe')
    f.write(content.encode('utf-16-le'))
PYEOF
  fi

  sym="${stem#BLUEGATE_}"
  # Remove stale JSON from all tester agent sandboxes
  find "$TESTER_BASE" -name "BLUEGATE_${sym}_result.json" -delete 2>/dev/null || true

  # ShutdownTerminal=1 in ini — exits after test; OnTester() writes JSON before exit
  WINEDLLOVERRIDES="mmdevapi=disabled" WINEDEBUG="-all" \
  "$WINE" "$TERMINAL" "/config:${win_ini}" /portable >/dev/null 2>&1 &
  WINE_PID=$!

  echo "    waiting for terminal to exit..."
  for i in $(seq 1 120); do
    sleep 5
    if ! kill -0 $WINE_PID 2>/dev/null; then
      echo "    terminal exited (${i}x5s)"
      break
    fi
  done

  if kill -0 $WINE_PID 2>/dev/null; then
    echo "    timeout — force killing"
    kill $WINE_PID 2>/dev/null || true
    sleep 3
    kill -9 $WINE_PID 2>/dev/null || true
  fi
  wait $WINE_PID 2>/dev/null || true

  # Collect JSON result written by OnTester() — search all tester agent sandboxes
  json=$(find "$TESTER_BASE" -name "BLUEGATE_${sym}_result.json" 2>/dev/null | head -1)
  if [[ -n "$json" ]]; then
    cp "$json" "$REPORTS_DIR/"
    echo "    result: $(cat "$json")"
  else
    echo "    WARNING: no result JSON for $stem"
  fi

  done_count=$((done_count + 1))
  echo "    done"
done

echo "=== Completed $done_count backtests ==="
echo "    Reports in: $REPORTS_DIR"
