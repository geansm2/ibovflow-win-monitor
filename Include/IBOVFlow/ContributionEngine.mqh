//+------------------------------------------------------------------+
//| ContributionEngine.mqh                                           |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_CONTRIBUTION_ENGINE_MQH
#define IBOVFLOW_CONTRIBUTION_ENGINE_MQH

#include <IBOVFlow\Types.mqh>
#include <IBOVFlow\DataCollector.mqh>
#include <IBOVFlow\IbovWeights.mqh>

class CContributionEngine
{
private:
   ContributionRow   m_rows[];
   int               m_count;

   void              SortByPointsDesc()
   {
      for(int i = 0; i < m_count - 1; i++)
         for(int j = i + 1; j < m_count; j++)
            if(m_rows[j].points > m_rows[i].points)
            {
               ContributionRow t = m_rows[i];
               m_rows[i] = m_rows[j];
               m_rows[j] = t;
            }
   }

public:
                     CContributionEngine() : m_count(0) {}

   // points ~= weight% * return% * index_level / 100 (scaled proxy)
   bool              Compute(CDataCollector &data,
                             CIbovWeights &weights,
                             const double index_level = 130000.0)
   {
      m_count = weights.Count();
      ArrayResize(m_rows, m_count);

      for(int i = 0; i < m_count; i++)
      {
         IbovComponent c;
         weights.Get(i, c);

         MarketSnapshot snap;
         double ret = 0.0;
         if(data.GetSnapshot(c.symbol, snap))
            ret = snap.return_pct * 100.0;

         m_rows[i].symbol     = c.symbol;
         m_rows[i].weight     = c.weight;
         m_rows[i].return_pct = ret;
         m_rows[i].sector     = c.sector;
         m_rows[i].points     = (c.weight / 100.0) * ret * (index_level / 100.0);
      }

      SortByPointsDesc();
      return (m_count > 0);
   }

   int               Count() const { return m_count; }

   bool              Get(const int index, ContributionRow &out) const
   {
      if(index < 0 || index >= m_count)
         return false;
      out = m_rows[index];
      return true;
   }

   void              TopContributors(const int n, ContributionRow &out[])
   {
      int take = MathMin(n, m_count);
      ArrayResize(out, take);
      for(int i = 0; i < take; i++)
         out[i] = m_rows[i];
   }

   void              TopDraggers(const int n, ContributionRow &out[])
   {
      int take = 0;
      ArrayResize(out, 0);
      for(int i = m_count - 1; i >= 0 && take < n; i--)
      {
         if(m_rows[i].points >= 0.0)
            break;
         int idx = take++;
         ArrayResize(out, take);
         out[idx] = m_rows[i];
      }
   }

   double            TotalPoints() const
   {
      double sum = 0.0;
      for(int i = 0; i < m_count; i++)
         sum += m_rows[i].points;
      return sum;
   }
};

#endif // IBOVFLOW_CONTRIBUTION_ENGINE_MQH
