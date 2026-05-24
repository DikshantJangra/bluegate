//+------------------------------------------------------------------+
//| list_symbols.mq5                                                 |
//| Runs as an EA in Strategy Tester to list all available symbols   |
//+------------------------------------------------------------------+
#property copyright "BLUEGATE AI"
#property version   "1.00"

int OnInit()
{
   string filename = "available_symbols.txt";
   int fh = FileOpen(filename, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE)
   {
      Print("Error opening file");
      return INIT_FAILED;
   }

   int total = SymbolsTotal(false);
   FileWriteString(fh, "Total symbols in database: " + IntegerToString(total) + "\n\n");

   for(int i = 0; i < total; i++)
   {
      string name = SymbolName(i, false);
      FileWriteString(fh, name + "\n");
   }

   // Also check selected symbols in Market Watch
   int selected = SymbolsTotal(true);
   FileWriteString(fh, "\nTotal selected symbols in Market Watch: " + IntegerToString(selected) + "\n\n");
   for(int i = 0; i < selected; i++)
   {
      string name = SymbolName(i, true);
      FileWriteString(fh, name + "\n");
   }

   FileClose(fh);
   Print("Symbols list written to MQL5/Files/", filename);
   
   // Terminate test immediately
   ExpertRemove();
   return INIT_SUCCEEDED;
}

void OnTick() {}
