//+------------------------------------------------------------------+
//| SyntheticIbov.mqh                                                |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_SYNTHETIC_IBOV_MQH
#define IBOVFLOW_SYNTHETIC_IBOV_MQH

#include <IBOVFlow\ContributionEngine.mqh>

class CSyntheticIbov
{
private:
   double            m_synthetic_return_pct;
   double            m_real_ibov_return_pct;

public:
                     CSyntheticIbov() :
                     m_synthetic_return_pct(0.0),
                     m_real_ibov_return_pct(0.0) {}

   bool              Compute(CContributionEngine &contrib,
                             CDataCollector &data,
                             const string ibov_symbol)
   {
      m_synthetic_return_pct = 0.0;
      int n = contrib.Count();
      for(int i = 0; i < n; i++)
      {
         ContributionRow row;
         contrib.Get(i, row);
         m_synthetic_return_pct += (row.weight / 100.0) * row.return_pct;
      }

      MarketSnapshot ibov;
      m_real_ibov_return_pct = 0.0;
      if(data.GetSnapshot(ibov_symbol, ibov))
         m_real_ibov_return_pct = ibov.return_pct * 100.0;

      return true;
   }

   double            SyntheticReturnPct() const { return m_synthetic_return_pct; }
   double            RealReturnPct() const { return m_real_ibov_return_pct; }
   double            DivergencePct() const { return m_real_ibov_return_pct - m_synthetic_return_pct; }
};

#endif // IBOVFLOW_SYNTHETIC_IBOV_MQH
