//+------------------------------------------------------------------+
//| SnapshotLogger.mqh - CSV log (Fase 6 / pre-SQLite)               |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_SNAPSHOT_LOGGER_MQH
#define IBOVFLOW_SNAPSHOT_LOGGER_MQH

#include <IBOVFlow\Types.mqh>

class CSnapshotLogger
{
private:
   string            m_filename;
   bool              m_header_written;

   bool              FileExists()
   {
      int fh = FileOpen(m_filename, FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
      if(fh == INVALID_HANDLE)
         return false;
      FileClose(fh);
      return true;
   }

   void              WriteHeader()
   {
      int fh = FileOpen(m_filename, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
      if(fh == INVALID_HANDLE)
         return;
      FileWrite(fh,
                "time", "win_prem", "carry", "residual", "ibov_real", "ibov_synth", "div",
                "spread_z", "adv", "dec", "alerts",
                "top1", "top1_pts", "top2", "top2_pts", "top3", "top3_pts", "drag1", "drag1_pts");
      FileClose(fh);
      m_header_written = true;
   }

public:
                     CSnapshotLogger() : m_filename("ibov_flow_log.csv"), m_header_written(false) {}

   void              SetFilename(const string name)
   {
      if(name != "")
         m_filename = name;
   }

   bool              Append(const FlowSnapshot &snap)
   {
      if(!m_header_written && !FileExists())
         WriteHeader();
      else
         m_header_written = true;

      int fh = FileOpen(m_filename, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
      if(fh == INVALID_HANDLE)
         return false;

      FileSeek(fh, 0, SEEK_END);
      string top1 = "", top2 = "", top3 = "", drag1 = "";
      double top1_pts = 0, top2_pts = 0, top3_pts = 0, drag1_pts = 0;
      
      if(snap.contributor_count > 0) { top1 = snap.top_contributors[0].symbol; top1_pts = snap.top_contributors[0].points; }
      if(snap.contributor_count > 1) { top2 = snap.top_contributors[1].symbol; top2_pts = snap.top_contributors[1].points; }
      if(snap.contributor_count > 2) { top3 = snap.top_contributors[2].symbol; top3_pts = snap.top_contributors[2].points; }
      if(snap.dragger_count > 0)     { drag1 = snap.top_draggers[0].symbol; drag1_pts = snap.top_draggers[0].points; }

      FileWrite(fh,
                TimeToString(snap.time, TIME_DATE|TIME_SECONDS),
                DoubleToString(snap.win_premium_pts, 2),
                DoubleToString(snap.win_carry_theory_pts, 2),
                DoubleToString(snap.win_carry_residual_pts, 2),
                DoubleToString(snap.ibov_real, 4),
                DoubleToString(snap.ibov_synthetic_pct, 4),
                DoubleToString(snap.ibov_divergence_pct, 4),
                DoubleToString(snap.spread.z_score, 4),
                IntegerToString(snap.breadth.advancing),
                IntegerToString(snap.breadth.declining),
                IntegerToString(snap.alert_count),
                top1, DoubleToString(top1_pts, 2),
                top2, DoubleToString(top2_pts, 2),
                top3, DoubleToString(top3_pts, 2),
                drag1, DoubleToString(drag1_pts, 2));
      FileClose(fh);
      return true;
   }
};

#endif // IBOVFLOW_SNAPSHOT_LOGGER_MQH
