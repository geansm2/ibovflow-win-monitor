//+------------------------------------------------------------------+
//| IbovWeights.mqh - theoretical IBOV portfolio                     |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_IBOV_WEIGHTS_MQH
#define IBOVFLOW_IBOV_WEIGHTS_MQH

#include <IBOVFlow\Types.mqh>

class CIbovWeights
{
private:
   IbovComponent     m_components[];
   int               m_count;
   string            m_weights_file;
   string            m_sectors_file;
   datetime          m_last_load;
   bool              m_allow_embedded_fallback;

   string            m_sector_symbols[];
   string            m_sector_names[];

   string            Trim(const string s)
   {
      string t = s;
      StringTrimLeft(t);
      StringTrimRight(t);
      return t;
   }

   int               OpenCsvFile(const string filename, bool &used_common)
   {
      used_common = false;
      ResetLastError();
      int fh = FileOpen(filename, FILE_READ | FILE_CSV | FILE_ANSI, ',');
      if(fh != INVALID_HANDLE)
         return fh;

      ResetLastError();
      fh = FileOpen(filename, FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
      if(fh != INVALID_HANDLE)
      {
         used_common = true;
         return fh;
      }
      return INVALID_HANDLE;
   }

   bool              WriteCsvToCommon(const string filename, const string &lines[], const int line_count)
   {
      ResetLastError();
      int fh = FileOpen(filename, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
      if(fh == INVALID_HANDLE)
         return false;

      for(int i = 0; i < line_count; i++)
      {
         string parts[];
         if(StringSplit(lines[i], ',', parts) < 2)
            continue;
         FileWrite(fh, Trim(parts[0]), Trim(parts[1]));
      }
      FileClose(fh);
      return true;
   }

   void              ClearSectorCache()
   {
      ArrayResize(m_sector_symbols, 0);
      ArrayResize(m_sector_names, 0);
   }

   void              PutSector(const string symbol, const string sector)
   {
      int idx = ArraySize(m_sector_symbols);
      ArrayResize(m_sector_symbols, idx + 1);
      ArrayResize(m_sector_names, idx + 1);
      m_sector_symbols[idx] = symbol;
      m_sector_names[idx]   = sector;
   }

   bool              LoadSectorMap()
   {
      ClearSectorCache();

      bool used_common = false;
      int fh = OpenCsvFile(m_sectors_file, used_common);
      if(fh == INVALID_HANDLE)
         return false;

      while(!FileIsEnding(fh))
      {
         string sym = Trim(FileReadString(fh));
         string sec = Trim(FileReadString(fh));
         if(sym == "" || sym == "symbol" || sec == "")
            continue;
         PutSector(sym, sec);
      }
      FileClose(fh);
      return (ArraySize(m_sector_symbols) > 0);
   }

   string            SectorFor(const string symbol)
   {
      for(int i = 0; i < ArraySize(m_sector_symbols); i++)
         if(m_sector_symbols[i] == symbol)
            return m_sector_names[i];
      return "outros";
   }

   void              LoadDefaultSectors()
   {
      ClearSectorCache();
      PutSector("PETR4", "energia");
      PutSector("VALE3", "commodities");
      PutSector("ITUB4", "financeiro");
      PutSector("BBDC4", "financeiro");
      PutSector("BBAS3", "financeiro");
      PutSector("ABEV3", "consumo");
      PutSector("WEGE3", "industrial");
      PutSector("RENT3", "varejo");
      PutSector("SUZB3", "commodities");
      PutSector("MGLU3", "varejo");
   }

   bool              FinalizeComponents(IbovComponent &tmp[], const int loaded, const string source)
   {
      if(loaded <= 0)
         return false;

      double sum = 0.0;
      for(int i = 0; i < loaded; i++)
         sum += tmp[i].weight;

      m_count = loaded;
      ArrayResize(m_components, m_count);
      for(int i = 0; i < m_count; i++)
      {
         m_components[i] = tmp[i];
         if(sum > 0.0)
            m_components[i].weight = (m_components[i].weight / sum) * 100.0;
      }

      m_last_load = TimeCurrent();
      Print("IBOVFlow: loaded ", m_count, " components (", source, ")");
      return true;
   }

   bool              LoadFromHandle(const int fh, const string source)
   {
      IbovComponent tmp[];
      int loaded = 0;

      while(!FileIsEnding(fh))
      {
         string sym = Trim(FileReadString(fh));
         string wstr = Trim(FileReadString(fh));
         if(sym == "" || sym == "symbol")
            continue;

         double w = StringToDouble(wstr);
         if(w <= 0.0)
            continue;

         int idx = loaded++;
         ArrayResize(tmp, loaded);
         tmp[idx].symbol = sym;
         tmp[idx].weight = w;
         tmp[idx].sector = SectorFor(sym);
      }
      FileClose(fh);
      return FinalizeComponents(tmp, loaded, source);
   }

   bool              LoadEmbeddedDefaults()
   {
      if(!LoadSectorMap())
         LoadDefaultSectors();

      string rows[] =
      {
         "PETR4,11.2",
         "VALE3,13.8",
         "ITUB4,7.5",
         "BBDC4,5.4",
         "BBAS3,4.2",
         "ABEV3,3.8",
         "WEGE3,3.5",
         "RENT3,2.9",
         "SUZB3,2.7",
         "MGLU3,2.4"
      };

      IbovComponent tmp[];
      int loaded = 0;
      for(int i = 0; i < ArraySize(rows); i++)
      {
         string parts[];
         if(StringSplit(rows[i], ',', parts) < 2)
            continue;

         string sym = Trim(parts[0]);
         double w   = StringToDouble(Trim(parts[1]));
         if(sym == "" || w <= 0.0)
            continue;

         int idx = loaded++;
         ArrayResize(tmp, loaded);
         tmp[idx].symbol = sym;
         tmp[idx].weight = w;
         tmp[idx].sector = SectorFor(sym);
      }

      return FinalizeComponents(tmp, loaded, "embedded defaults");
   }

   bool              BootstrapCommonFiles()
   {
      string weights[] =
      {
         "PETR4,11.2", "VALE3,13.8", "ITUB4,7.5", "BBDC4,5.4", "BBAS3,4.2",
         "ABEV3,3.8", "WEGE3,3.5", "RENT3,2.9", "SUZB3,2.7", "MGLU3,2.4"
      };
      string sectors[] =
      {
         "PETR4,energia", "VALE3,commodities", "ITUB4,financeiro", "BBDC4,financeiro",
         "BBAS3,financeiro", "ABEV3,consumo", "WEGE3,industrial", "RENT3,varejo",
         "SUZB3,commodities", "MGLU3,varejo"
      };

      bool ok_w = WriteCsvToCommon(m_weights_file, weights, ArraySize(weights));
      bool ok_s = WriteCsvToCommon(m_sectors_file, sectors, ArraySize(sectors));
      if(ok_w && ok_s)
         Print("IBOVFlow: created ", m_weights_file, " and ", m_sectors_file,
               " in Terminal\\Common\\Files");
      return (ok_w && ok_s);
   }

public:
                     CIbovWeights() : m_count(0), m_last_load(0), m_allow_embedded_fallback(true)
   {
      m_weights_file = "ibov_weights.csv";
      m_sectors_file = "sectors.csv";
   }

   void              SetFiles(const string weights, const string sectors)
   {
      if(weights != "") m_weights_file = weights;
      if(sectors != "") m_sectors_file = sectors;
   }

   void              SetAllowEmbeddedFallback(const bool allow) { m_allow_embedded_fallback = allow; }

   bool              Load()
   {
      if(!LoadSectorMap())
         LoadDefaultSectors();

      bool used_common = false;
      int fh = OpenCsvFile(m_weights_file, used_common);
      if(fh != INVALID_HANDLE)
      {
         string src = m_weights_file + (used_common ? " [Common]" : " [Data]");
         return LoadFromHandle(fh, src);
      }

      int err = GetLastError();
      Print("IBOVFlow: cannot open ", m_weights_file, " in MQL5\\Files or Common\\Files err=", err);

      if(BootstrapCommonFiles())
      {
         fh = OpenCsvFile(m_weights_file, used_common);
         if(fh != INVALID_HANDLE)
         {
            string src = m_weights_file + " [Common bootstrap]";
            return LoadFromHandle(fh, src);
         }
      }

      if(!m_allow_embedded_fallback)
         return false;

      Print("IBOVFlow: using embedded portfolio (enable CSV in Common\\Files for custom weights)");
      return LoadEmbeddedDefaults();
   }

   bool              Reload() { return Load(); }

   datetime          LastLoadTime() const { return m_last_load; }
   int               Count() const { return m_count; }

   bool              Get(const int index, IbovComponent &out) const
   {
      if(index < 0 || index >= m_count)
         return false;
      out = m_components[index];
      return true;
   }

   int               Find(const string symbol) const
   {
      for(int i = 0; i < m_count; i++)
         if(m_components[i].symbol == symbol)
            return i;
      return -1;
   }

   void              SymbolsToArray(string &symbols[])
   {
      ArrayResize(symbols, m_count);
      for(int i = 0; i < m_count; i++)
         symbols[i] = m_components[i].symbol;
   }

   // Keep top N weights (tester RAM/CPU)
   void              TrimToTopByWeight(const int max_count)
   {
      if(max_count <= 0 || m_count <= max_count)
         return;

      for(int i = 0; i < m_count - 1; i++)
         for(int j = i + 1; j < m_count; j++)
            if(m_components[j].weight > m_components[i].weight)
            {
               IbovComponent t = m_components[i];
               m_components[i] = m_components[j];
               m_components[j] = t;
            }

      ArrayResize(m_components, max_count);
      m_count = max_count;

      double sum = 0.0;
      for(int i = 0; i < m_count; i++)
         sum += m_components[i].weight;
      if(sum > 0.0)
      {
         for(int i = 0; i < m_count; i++)
            m_components[i].weight = (m_components[i].weight / sum) * 100.0;
      }
      Print("IBOVFlow: portfolio trimmed to top ", m_count, " by weight");
   }
};

#endif // IBOVFLOW_IBOV_WEIGHTS_MQH
