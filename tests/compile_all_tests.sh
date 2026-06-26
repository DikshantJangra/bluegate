#!/bin/bash
# Syncs test files to MT5 directory and compiles all of them via Wine metaeditor64
set -euo pipefail

WINE="/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine"
export WINEPREFIX="/Users/dikshantjangra/Library/Application Support/net.metaquotes.wine.metatrader5"
MT5_DIR="$WINEPREFIX/drive_c/Program Files/MetaTrader 5"
MT5_BLUEGATE="$MT5_DIR/MQL5/Experts/BLUEGATE"

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "=== Syncing project to MT5 folder ==="
rsync -a --delete \
  --exclude='.git' \
  --exclude='configs' \
  --exclude='reports/*.html' \
  --exclude='*.ex5' \
  "$PROJECT_DIR/" "$MT5_BLUEGATE/"

TEST_FILES=(
  "RunTests.mq5"
  "run_tests.mq5"
  "TestSwingStructure.mq5"
  "TestCandleFilter.mq5"
  "test_EA_Position.mq5"
  "test_FVG.mq5"
  "Test_MSS.mq5"
)

echo "=== Compiling MQL5 Unit Tests ==="

for FILE in "${TEST_FILES[@]}"; do
  echo "--- Compiling $FILE ---"
  
  rm -f "$MT5_BLUEGATE/tests/${FILE%.mq5}.ex5"
  
  "$WINE" "C:/Program Files/MetaTrader 5/MetaEditor64.exe" \
    /log \
    /compile:"X:\\Experts\\BLUEGATE\\tests\\${FILE}" \
    /inc:"X:" >/dev/null 2>&1 || true
    
  LOG_FILE="$MT5_BLUEGATE/tests/${FILE%.mq5}.log"
  if [ -f "$LOG_FILE" ]; then
    iconv -f UTF-16LE -t UTF-8 "$LOG_FILE" > "${FILE%.mq5}.utf8.log" || cp "$LOG_FILE" "${FILE%.mq5}.utf8.log"
    if grep -q "Result: 0 errors" "${FILE%.mq5}.utf8.log"; then
      echo "✅ $FILE compiled successfully!"
      # Copy compiled file back to workspace
      cp "$MT5_BLUEGATE/tests/${FILE%.mq5}.ex5" "$PROJECT_DIR/tests/" 2>/dev/null || true
    else
      echo "❌ $FILE compilation FAILED:"
      cat "${FILE%.mq5}.utf8.log"
    fi
    rm -f "${FILE%.mq5}.utf8.log"
  else
    echo "❌ $FILE compilation FAILED (no log file found)"
  fi
done

echo "=== Compilation Check Completed ==="
