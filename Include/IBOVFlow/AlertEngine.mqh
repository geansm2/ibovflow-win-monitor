//+------------------------------------------------------------------+
//| AlertEngine.mqh                                                  |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_ALERT_ENGINE_MQH
#define IBOVFLOW_ALERT_ENGINE_MQH

#include <IBOVFlow\Types.mqh>
#include <IBOVFlow\ContributionEngine.mqh>

class CAlertEngine
{
private:
   FlowAlert         m_alerts[];
   int               m_count;

   void              Push(const string type, const string msg, const int severity)
   {
      if(m_count >= IBOVFLOW_MAX_ALERTS)
         return;
      int i = m_count++;
      ArrayResize(m_alerts, m_count);
      m_alerts[i].time     = TimeCurrent();
      m_alerts[i].type     = type;
      m_alerts[i].message  = msg;
      m_alerts[i].severity = severity;
   }

public:
                     CAlertEngine() : m_count(0) {}

   void              Clear() { m_count = 0; ArrayResize(m_alerts, 0); }

   void              Evaluate(const FlowSnapshot &snap, CContributionEngine &contrib)
   {
      Clear();

      if(MathAbs(snap.spread.z_score) >= 2.0)
      {
         string dir = (snap.spread.z_score > 0) ? "compradora" : "vendedora";
         Push("SPREAD_EXTREME",
              StringFormat("Spread WIN z=%.2f (exaustao %s)", snap.spread.z_score, dir),
              2);
      }

      if(snap.breadth.advancing < snap.breadth.declining &&
         snap.ibov_synthetic_pct > 0.15)
      {
         Push("BREADTH_DIVERGENCE",
              "Indice positivo com breadth negativo",
              2);
      }

      if(snap.breadth.declining > snap.breadth.advancing * 3)
         Push("BREADTH_COLLAPSE", "Breadth collapse intraday", 3);

      ContributionRow top[];
      contrib.TopContributors(1, top);
      if(ArraySize(top) == 1 && top[0].points > 0 && snap.ibov_synthetic_pct > 0)
      {
         double share = (contrib.TotalPoints() != 0.0)
                        ? top[0].points / contrib.TotalPoints() : 0.0;
         if(share > 0.45)
            Push("DOMINANCE",
                 StringFormat("Indice sustentado por %s", top[0].symbol),
                 2);
      }

      if(MathAbs(snap.win_premium_pts) > 300.0)
         Push("WIN_DIVERGENCE",
              StringFormat("WIN premium %.0f pts vs cash", snap.win_premium_pts),
              2);
   }

   int               Count() const { return m_count; }

   bool              Get(const int i, FlowAlert &out) const
   {
      if(i < 0 || i >= m_count) return false;
      out = m_alerts[i];
      return true;
   }
};

#endif // IBOVFLOW_ALERT_ENGINE_MQH
