//+------------------------------------------------------------------+
//| DatabaseLogger.mqh                                               |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_DATABASE_LOGGER_MQH
#define IBOVFLOW_DATABASE_LOGGER_MQH

#include <IBOVFlow\Types.mqh>

class CDatabaseLogger
{
private:
   string            m_filename;
   int               m_db;
   
   bool              InitDB()
   {
      // Abrindo o banco na pasta Common para facilitar o acesso de fora (ex: Python)
      m_db = DatabaseOpen(m_filename, DATABASE_OPEN_READWRITE | DATABASE_OPEN_CREATE | DATABASE_OPEN_COMMON);
      if(m_db == INVALID_HANDLE)
      {
         Print("DatabaseLogger: Failed to open DB ", m_filename, " Error: ", GetLastError());
         return false;
      }
      
      string create_table = "CREATE TABLE IF NOT EXISTS snapshots ("
                            "id INTEGER PRIMARY KEY AUTOINCREMENT,"
                            "time TEXT,"
                            "win_prem REAL,"
                            "carry REAL,"
                            "residual REAL,"
                            "ibov_real REAL,"
                            "ibov_synth REAL,"
                            "div REAL,"
                            "spread_z REAL,"
                            "adv INTEGER,"
                            "dec INTEGER,"
                            "alerts INTEGER,"
                            "top1 TEXT,"
                            "top1_pts REAL,"
                            "top2 TEXT,"
                            "top2_pts REAL,"
                            "top3 TEXT,"
                            "top3_pts REAL,"
                            "drag1 TEXT,"
                            "drag1_pts REAL"
                            ");";
                            
      if(!DatabaseExecute(m_db, create_table))
      {
         Print("DatabaseLogger: Failed to create table. Error: ", GetLastError());
         return false;
      }
      return true;
   }

public:
                     CDatabaseLogger() : m_filename("ibov_flow_db.sqlite"), m_db(INVALID_HANDLE) {}
                    ~CDatabaseLogger() 
                    {
                       if(m_db != INVALID_HANDLE) 
                          DatabaseClose(m_db);
                    }

   void              SetFilename(const string name)
   {
      if(name != "")
         m_filename = name;
   }

   bool              Append(const FlowSnapshot &snap)
   {
      if(m_db == INVALID_HANDLE)
      {
         if(!InitDB()) return false;
      }
      
      string sql = "INSERT INTO snapshots (time, win_prem, carry, residual, ibov_real, ibov_synth, div, spread_z, adv, dec, alerts, top1, top1_pts, top2, top2_pts, top3, top3_pts, drag1, drag1_pts) "
                   "VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16, ?17, ?18, ?19)";
                   
      int req = DatabasePrepare(m_db, sql);
      if(req == INVALID_HANDLE)
      {
         Print("DatabaseLogger: Failed to prepare insert. Error: ", GetLastError());
         return false;
      }
      
      string top1 = "", top2 = "", top3 = "", drag1 = "";
      double top1_pts = 0, top2_pts = 0, top3_pts = 0, drag1_pts = 0;
      
      if(snap.contributor_count > 0) { top1 = snap.top_contributors[0].symbol; top1_pts = snap.top_contributors[0].points; }
      if(snap.contributor_count > 1) { top2 = snap.top_contributors[1].symbol; top2_pts = snap.top_contributors[1].points; }
      if(snap.contributor_count > 2) { top3 = snap.top_contributors[2].symbol; top3_pts = snap.top_contributors[2].points; }
      if(snap.dragger_count > 0)     { drag1 = snap.top_draggers[0].symbol; drag1_pts = snap.top_draggers[0].points; }

      // Bind index is 0-based in MQL5
      DatabaseBind(req, 0, TimeToString(snap.time, TIME_DATE|TIME_SECONDS));
      DatabaseBind(req, 1, snap.win_premium_pts);
      DatabaseBind(req, 2, snap.win_carry_theory_pts);
      DatabaseBind(req, 3, snap.win_carry_residual_pts);
      DatabaseBind(req, 4, snap.ibov_real);
      DatabaseBind(req, 5, snap.ibov_synthetic_pct);
      DatabaseBind(req, 6, snap.ibov_divergence_pct);
      DatabaseBind(req, 7, snap.spread.z_score);
      DatabaseBind(req, 8, snap.breadth.advancing);
      DatabaseBind(req, 9, snap.breadth.declining);
      DatabaseBind(req, 10, snap.alert_count);
      DatabaseBind(req, 11, top1);
      DatabaseBind(req, 12, top1_pts);
      DatabaseBind(req, 13, top2);
      DatabaseBind(req, 14, top2_pts);
      DatabaseBind(req, 15, top3);
      DatabaseBind(req, 16, top3_pts);
      DatabaseBind(req, 17, drag1);
      DatabaseBind(req, 18, drag1_pts);
      
      // Execute a query
      bool res = DatabaseRead(req);
      DatabaseFinalize(req);
      return res;
   }
};

#endif // IBOVFLOW_DATABASE_LOGGER_MQH
