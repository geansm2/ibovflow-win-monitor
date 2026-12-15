//+------------------------------------------------------------------+
//| BreadthEngine.mqh                                                |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_BREADTH_ENGINE_MQH
#define IBOVFLOW_BREADTH_ENGINE_MQH

#include <IBOVFlow\DataCollector.mqh>
#include <IBOVFlow\IbovWeights.mqh>

class CBreadthEngine
{
private:
   BreadthState      m_state;
   int               m_cumulative_ad;
   bool              m_extended_metrics;

   bool              AboveVWAP(const string symbol)
   {
      MqlRates rates[];
      int copied = CopyRates(symbol, PERIOD_M5, 0, 48, rates);
      if(copied < 2)
         return false;

      double vol_sum = 0.0;
      double pv_sum  = 0.0;
      for(int i = 0; i < copied; i++)
      {
         double tp = (rates[i].high + rates[i].low + rates[i].close) / 3.0;
         double v  = (double)rates[i].tick_volume;
         pv_sum  += tp * v;
         vol_sum += v;
      }
      if(vol_sum <= 0.0)
         return false;

      double vwap = pv_sum / vol_sum;
      double last = SymbolInfoDouble(symbol, SYMBOL_LAST);
      return (last > vwap);
   }

   bool              AboveMA(const string symbol, const int period = 20)
   {
      double ma[];
      ArraySetAsSeries(ma, true);
      int h = iMA(symbol, PERIOD_M5, period, 0, MODE_SMA, PRICE_CLOSE);
      if(h == INVALID_HANDLE)
         return false;

      if(CopyBuffer(h, 0, 0, 1, ma) < 1)
      {
         IndicatorRelease(h);
         return false;
      }
      double last = SymbolInfoDouble(symbol, SYMBOL_LAST);
      IndicatorRelease(h);
      return (last > ma[0]);
   }

public:
                     CBreadthEngine() : m_cumulative_ad(0), m_extended_metrics(true)
   {
      ZeroMemory(m_state);
   }

   void              SetExtendedMetrics(const bool on) { m_extended_metrics = on; }

   bool              Compute(CDataCollector &data, CIbovWeights &weights)
   {
      m_state.advancing = 0;
      m_state.declining = 0;
      m_state.unchanged = 0;

      int above_vwap = 0;
      int above_ma   = 0;
      int measured   = 0;
      int total      = weights.Count();

      for(int i = 0; i < total; i++)
      {
         IbovComponent c;
         weights.Get(i, c);

         MarketSnapshot snap;
         if(!data.GetSnapshot(c.symbol, snap))
            continue;

         measured++;
         double ret = snap.return_pct;
         if(ret > 0.00005)
            m_state.advancing++;
         else if(ret < -0.00005)
            m_state.declining++;
         else
            m_state.unchanged++;

         if(m_extended_metrics)
         {
            if(AboveVWAP(c.symbol))
               above_vwap++;
            if(AboveMA(c.symbol))
               above_ma++;
         }
      }

      m_state.advance_decline = m_state.advancing - m_state.declining;
      m_cumulative_ad += m_state.advance_decline;
      m_state.cumulative_ad = m_cumulative_ad;

      if(measured > 0)
      {
         if(m_extended_metrics)
         {
            m_state.pct_above_vwap = 100.0 * above_vwap / measured;
            m_state.pct_above_ma   = 100.0 * above_ma / measured;
         }
         else
         {
            m_state.pct_above_vwap = 0.0;
            m_state.pct_above_ma   = 0.0;
         }
      }
      return true;
   }

   void              GetState(BreadthState &out) const { out = m_state; }
};

#endif // IBOVFLOW_BREADTH_ENGINE_MQH
