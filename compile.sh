#!/usr/bin/env bash
set -euo pipefail

WINE="/Applications/MetaTrader 5.app/Contents/SharedSupport/wine/bin/wine"
export WINEPREFIX="/Users/dikshantjangra/Library/Application Support/net.metaquotes.wine.metatrader5"
MT5_DIR="$WINEPREFIX/drive_c/Program Files/MetaTrader 5"
MT5_WIN="C:\\Program Files\\MetaTrader 5"
MQL5_WIN="${MT5_WIN}\\MQL5"

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
MT5_BLUEGATE="$MT5_DIR/MQL5/Experts/BLUEGATE"

echo "--- Syncing project to MT5 MQL5 dir ---"
rsync -a --delete \
  --exclude='.git' \
  --exclude='configs' \
  --exclude='reports/*.html' \
  --exclude='*.ex5' \
  "$PROJECT_DIR/" "$MT5_BLUEGATE/"

echo "--- Compiling BLUEGATE_Indicator ---"
"$WINE" "${MT5_WIN}\\metaeditor64.exe" \
  /compile:"${MQL5_WIN}\\Experts\\BLUEGATE\\indicators\\BLUEGATE_Indicator.mq5" \
  /log 2>&1

echo "--- Compiling BLUEGATE_EA ---"
"$WINE" "${MT5_WIN}\\metaeditor64.exe" \
  /compile:"${MQL5_WIN}\\Experts\\BLUEGATE\\experts\\BLUEGATE_EA.mq5" \
  /log 2>&1

echo "--- Done ---"
