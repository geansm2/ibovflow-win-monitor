//+------------------------------------------------------------------+
//| SpreadEngine.mqh - WIN vs synthetic/cash                         |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_SPREAD_ENGINE_MQH
#define IBOVFLOW_SPREAD_ENGINE_MQH

#include <IBOVFlow\Types.mqh>

class CSpreadEngine
{
private:
   double            m_history[];
   int               m_window;
   int               m_hist_count;
   SpreadState       m_state;

   double            Mean(const int count) const
   {
      if(count <= 0) return 0.0;
      double s = 0.0;
      int start = m_hist_count - count;
      for(int i = start; i < m_hist_count; i++)
         s += m_history[i];
      return s / count;
   }

   double            StdDev(const int count, const double mean) const
   {
      if(count <= 1) return 0.0;
      double acc = 0.0;
      int start = m_hist_count - count;
      for(int i = start; i < m_hist_count; i++)
      {
         double d = m_history[i] - mean;
         acc += d * d;
      }
      return MathSqrt(acc / (count - 1));
   }

   void              PushHistory(const double value)
   {
      int cap = m_window * 4;
      if(cap < 64) cap = 64;
      if(m_hist_count >= cap)
      {
         for(int i = 1; i < m_hist_count; i++)
            m_history[i - 1] = m_history[i];
         m_hist_count--;
      }
      int idx = m_hist_count++;
      ArrayResize(m_history, m_hist_count);
      m_history[idx] = value;
   }

public:
                     CSpreadEngine() : m_window(60), m_hist_count(0)
   {
      ZeroMemory(m_state);
   }

   void              SetWindow(const int bars) { m_window = MathMax(10, bars); }

   bool              Update(const double win_last,
                            const double ibov_real,
                            const double synthetic_return_pct,
                            const double index_scale = 130000.0)
   {
      double synth_level = index_scale * (1.0 + synthetic_return_pct / 100.0);
      m_state.spread_raw = win_last - synth_level;
      m_state.spread_pts = win_last - ibov_real;

      PushHistory(m_state.spread_pts);

      int use = MathMin(m_window, m_hist_count);
      m_state.rolling_mean = Mean(use);
      m_state.rolling_std  = StdDev(use, m_state.rolling_mean);
      if(m_state.rolling_std <= 0.0)
         m_state.z_score = 0.0;
      else
         m_state.z_score = (m_state.spread_pts - m_state.rolling_mean) / m_state.rolling_std;

      m_state.upper_band = m_state.rolling_mean + 2.0 * m_state.rolling_std;
      m_state.lower_band = m_state.rolling_mean - 2.0 * m_state.rolling_std;
      return true;
   }

   void              GetState(SpreadState &out) const { out = m_state; }
};

#endif // IBOVFLOW_SPREAD_ENGINE_MQH
