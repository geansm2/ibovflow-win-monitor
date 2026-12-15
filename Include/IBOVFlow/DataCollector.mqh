//+------------------------------------------------------------------+
//| DataCollector.mqh                                                |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_DATA_COLLECTOR_MQH
#define IBOVFLOW_DATA_COLLECTOR_MQH

#include <IBOVFlow\Types.mqh>

class CDataCollector
{
private:
   string            m_symbols[];
   MarketSnapshot    m_snapshots[];
   double            m_open_day[];
   datetime          m_open_bar_time[];
   bool              m_selected[];
   int               m_count;
   bool              m_add_to_market_watch;
   bool              m_fast_d1_open;
   datetime          m_session_d1_time;

   bool              FetchOpen(const string symbol, double &open_price, datetime &bar_time)
   {
      MqlRates rates[];
      int copied = CopyRates(symbol, PERIOD_D1, 0, 1, rates);
      if(copied < 1)
         return false;
      open_price = rates[0].open;
      bar_time   = rates[0].time;
      return (open_price > 0.0);
   }

   void              EnsureSelected(const int idx)
   {
      if(idx < 0 || idx >= m_count || m_selected[idx])
         return;
      if(SymbolSelect(m_symbols[idx], m_add_to_market_watch))
         m_selected[idx] = true;
   }

public:
                     CDataCollector() : m_count(0), m_add_to_market_watch(true),
                     m_fast_d1_open(false), m_session_d1_time(0)
   {}

   void              SetAddToMarketWatch(const bool add) { m_add_to_market_watch = add; }
   void              SetFastD1Open(const bool on) { m_fast_d1_open = on; }

   void              SyncSessionDay(const datetime d1_time)
   {
      if(d1_time <= 0)
         return;
      if(m_session_d1_time != 0 && d1_time == m_session_d1_time)
         return;
      m_session_d1_time = d1_time;
      for(int i = 0; i < m_count; i++)
      {
         m_open_day[i] = 0.0;
         m_open_bar_time[i] = 0;
      }
   }

   bool              Init(const string &extra_symbols[])
   {
      ArrayResize(m_symbols, 0);
      ArrayResize(m_snapshots, 0);
      ArrayResize(m_open_day, 0);
      ArrayResize(m_open_bar_time, 0);
      ArrayResize(m_selected, 0);
      m_count = 0;
      m_session_d1_time = 0;

      int n = ArraySize(extra_symbols);
      for(int i = 0; i < n; i++)
         AddSymbol(extra_symbols[i], false);

      return true;
   }

   void              AddSymbol(const string symbol, const bool select_now = false)
   {
      if(symbol == "" || FindSymbol(symbol) >= 0)
         return;

      int idx = m_count;
      m_count++;
      ArrayResize(m_symbols, m_count);
      ArrayResize(m_snapshots, m_count);
      ArrayResize(m_open_day, m_count);
      ArrayResize(m_open_bar_time, m_count);
      ArrayResize(m_selected, m_count);

      m_symbols[idx] = symbol;
      m_open_day[idx] = 0.0;
      m_open_bar_time[idx] = 0;
      m_selected[idx] = false;

      ZeroMemory(m_snapshots[idx]);
      m_snapshots[idx].symbol = symbol;

      if(select_now)
         EnsureSelected(idx);
   }

   int               FindSymbol(const string symbol) const
   {
      for(int i = 0; i < m_count; i++)
         if(m_symbols[i] == symbol)
            return i;
      return -1;
   }

   int               Count() const { return m_count; }

   string            SymbolAt(const int index) const
   {
      if(index < 0 || index >= m_count)
         return "";
      return m_symbols[index];
   }

   bool              UpdateAll()
   {
      bool ok = true;
      for(int i = 0; i < m_count; i++)
      {
         if(!UpdateSymbol(m_symbols[i]))
            ok = false;
      }
      return ok;
   }

   bool              UpdateSymbol(const string symbol)
   {
      int idx = FindSymbol(symbol);
      if(idx < 0)
         return false;

      EnsureSelected(idx);

      MarketSnapshot snap;
      snap.symbol = symbol;
      snap.last   = SymbolInfoDouble(symbol, SYMBOL_LAST);
      snap.bid    = SymbolInfoDouble(symbol, SYMBOL_BID);
      snap.ask    = SymbolInfoDouble(symbol, SYMBOL_ASK);
      snap.spread = (snap.ask > 0 && snap.bid > 0) ? (snap.ask - snap.bid) : 0.0;
      snap.volume = (double)SymbolInfoInteger(symbol, SYMBOL_VOLUME);
      snap.time   = TimeCurrent();

      if(snap.last <= 0.0)
         snap.last = (snap.bid + snap.ask) * 0.5;

      datetime bar_time = 0;
      double open_price = m_open_day[idx];
      if(open_price <= 0.0 || m_open_bar_time[idx] == 0)
      {
         bool got = false;
         if(m_fast_d1_open)
         {
            open_price = iOpen(symbol, PERIOD_D1, 0);
            bar_time   = iTime(symbol, PERIOD_D1, 0);
            got = (open_price > 0.0);
         }
         if(!got)
            got = FetchOpen(symbol, open_price, bar_time);

         if(got)
         {
            m_open_day[idx] = open_price;
            m_open_bar_time[idx] = bar_time;
         }
         else
            open_price = snap.last;
      }

      snap.open_day = open_price;
      if(snap.open_day > 0.0)
         snap.return_pct = (snap.last - snap.open_day) / snap.open_day;
      else
         snap.return_pct = 0.0;

      m_snapshots[idx] = snap;
      return (snap.last > 0.0);
   }

   void              ResetSessionOpens()
   {
      m_session_d1_time = 0;
      for(int i = 0; i < m_count; i++)
      {
         m_open_day[i] = 0.0;
         m_open_bar_time[i] = 0;
      }
   }

   bool              GetSnapshot(const string symbol, MarketSnapshot &out) const
   {
      int idx = FindSymbol(symbol);
      if(idx < 0)
         return false;
      out = m_snapshots[idx];
      return true;
   }

   bool              GetSnapshotByIndex(const int index, MarketSnapshot &out) const
   {
      if(index < 0 || index >= m_count)
         return false;
      out = m_snapshots[index];
      return true;
   }
};

#endif // IBOVFLOW_DATA_COLLECTOR_MQH
