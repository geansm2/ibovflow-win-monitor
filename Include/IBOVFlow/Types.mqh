//+------------------------------------------------------------------+
//| Types.mqh - IBOV Internal Flow Engine                            |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_TYPES_MQH
#define IBOVFLOW_TYPES_MQH

#define IBOVFLOW_MAX_COMPONENTS  120
#define IBOVFLOW_MAX_SECTORS     16
#define IBOVFLOW_MAX_ALERTS      32
#define IBOVFLOW_MAX_CORR_PAIRS  24

//--- Market tick snapshot
struct MarketSnapshot
{
   string   symbol;
   double   last;
   double   bid;
   double   ask;
   double   spread;
   double   volume;
   double   open_day;
   double   return_pct;
   datetime time;
};

//--- IBOV theoretical portfolio component
struct IbovComponent
{
   string   symbol;
   double   weight;
   string   sector;
};

//--- Per-stock contribution in index points (approx)
struct ContributionRow
{
   string   symbol;
   double   weight;
   double   return_pct;
   double   points;
   string   sector;
};

//--- Sector aggregate
struct SectorPressure
{
   string   sector;
   double   points;
   int      count;
};

//--- Spread statistics
struct SpreadState
{
   double   spread_raw;
   double   spread_pts;
   double   rolling_mean;
   double   rolling_std;
   double   z_score;
   double   upper_band;
   double   lower_band;
};

//--- Breadth metrics
struct BreadthState
{
   int      advancing;
   int      declining;
   int      unchanged;
   int      advance_decline;
   int      cumulative_ad;
   double   pct_above_vwap;
   double   pct_above_ma;
};

//--- Structural alert
struct FlowAlert
{
   datetime time;
   string   type;
   string   message;
   int      severity;   // 1=info 2=warn 3=critical
};

//--- Cash & carry (cash_dde.xlsm)
struct CashCarryState
{
   double   ibov_cash;
   double   win_last;
   double   du;
   double   rate_annual;
   double   rental_annual;
   double   juros_pts;
   double   fair_future;
   double   diff_last;
   double   rental_pts;
   double   diff_plus_rental;
   bool     auction_window;
   bool     used_theoretical;
};

//--- Engine output bundle (dashboard / logging)
struct FlowSnapshot
{
   datetime          time;
   double            ibov_real;
   double            ibov_synthetic_pct;
   double            ibov_divergence_pct;      // real - synthetic
   double            win_last;
   double            ibov_cash_level;
   double            win_premium_pts;          // WIN - IBOV cash
   double            win_carry_theory_pts;     // juros + DU (fair carry)
   double            win_carry_residual_pts;   // premio - carry teorico
   int               win_days_to_expiry;
   CashCarryState    cash_carry;
   SpreadState       spread;
   BreadthState      breadth;
   double            corr_win_ibov;
   int               contributor_count;
   int               dragger_count;
   ContributionRow   top_contributors[5];
   ContributionRow   top_draggers[5];
   SectorPressure    sectors[IBOVFLOW_MAX_SECTORS];
   int               sector_count;
   int               alert_count;
   FlowAlert         alerts[IBOVFLOW_MAX_ALERTS];
   string            verdict_text;
   string            decision_text;
   string            macro_text;
   string            regime_text;
   string            regime_col1[8];
   string            regime_col2[8];
   int               regime_lines;
   color             regime_cor1[8];
   color             regime_cor2[8];
   color             regime_title_color;
   //--- v1.16: matriz dominante multi-timeframe (Monitor_Regime)
   bool              dom_matrix_ready;
   int               dom_prev[5];        // 2=dom+, 1=neu+, -1=neu-, -2=dom-, 0=?
   int               dom_curr[5];
   double            dom_ema200_diff[5]; // preco - EMA200 do TF, em pts
   int               dom_remain_sec[5];  // segundos p/ fechar o candle atual
   double            dom_weighted;       // -1..+1, pesos D1/H1/M15/M5/M2
};

#endif // IBOVFLOW_TYPES_MQH
