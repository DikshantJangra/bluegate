#!/usr/bin/env bash
# Syncs project and compiles Indicator and EA via Wine metaeditor64 using X: drive
set -euo pipefail

WINE="/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine"
export WINEPREFIX="/Users/dikshantjangra/Library/Application Support/net.metaquotes.wine.metatrader5"
MT5_DIR="$WINEPREFIX/drive_c/Program Files/MetaTrader 5"

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
MT5_BLUEGATE="$MT5_DIR/MQL5/Experts/BLUEGATE"

echo "--- Syncing project to MT5 MQL5 dir ---"
rsync -a --delete \
  --exclude='.git' \
  --exclude='configs' \
  --exclude='reports/*.html' \
  --exclude='*.ex5' \
  "$PROJECT_DIR/" "$MT5_BLUEGATE/"

# Map X: drive symlink if it doesn't exist
mkdir -p "$WINEPREFIX/dosdevices"
if [ ! -L "$WINEPREFIX/dosdevices/x:" ]; then
  ln -s "../drive_c/Program Files/MetaTrader 5/MQL5" "$WINEPREFIX/dosdevices/x:"
fi

echo "--- Compiling BLUEGATE_Indicator ---"
"$WINE" "C:/Program Files/MetaTrader 5/MetaEditor64.exe" \
  /log \
  /compile:"X:\\Experts\\BLUEGATE\\indicators\\BLUEGATE_Indicator.mq5" \
  /inc:"X:" || true

echo "--- Compiling BLUEGATE_EA ---"
"$WINE" "C:/Program Files/MetaTrader 5/MetaEditor64.exe" \
  /log \
  /compile:"X:\\Experts\\BLUEGATE\\experts\\BLUEGATE_EA.mq5" \
  /inc:"X:" || true

# Verify compilation by checking timestamps of the generated EX5 files
echo "--- Verifying compilation ---"
IND_EX5="$MT5_DIR/MQL5/Experts/BLUEGATE/indicators/BLUEGATE_Indicator.ex5"
EA_EX5="$MT5_DIR/MQL5/Experts/BLUEGATE/experts/BLUEGATE_EA.ex5"

if [ -f "$IND_EX5" ]; then
  echo "✅ Indicator EX5 compiled successfully: $(ls -lh "$IND_EX5" | awk '{print $6, $7, $8}')"
else
  echo "❌ Indicator EX5 compilation FAILED"
  cat "$MT5_BLUEGATE/indicators/BLUEGATE_Indicator.log" || true
fi

if [ -f "$EA_EX5" ]; then
  echo "✅ EA EX5 compiled successfully: $(ls -lh "$EA_EX5" | awk '{print $6, $7, $8}')"
else
  echo "❌ EA EX5 compilation FAILED"
  cat "$MT5_BLUEGATE/experts/BLUEGATE_EA.log" || true
fi

echo "--- Syncing compiled EX5 files back to workspace ---"
cp "$IND_EX5" "$PROJECT_DIR/indicators/" 2>/dev/null || true
cp "$EA_EX5" "$PROJECT_DIR/experts/" 2>/dev/null || true

echo "--- Done ---"
