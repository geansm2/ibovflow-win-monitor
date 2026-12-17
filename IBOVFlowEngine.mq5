//+------------------------------------------------------------------+
//| IBOVFlowEngine.mq5 - IBOV Internal Flow Engine                   |
//|                                                                  |
//| Monitor de direcionamento do WINFUT (nao e setup de entrada).    |
//| Funde duas leituras:                                             |
//|  1) Fluxo interno do Ibovespa: contribuidores/draggers em        |
//|     pontos, pressao setorial, breadth, IBOV sintetico vs real,   |
//|     spread WIN-IBOV e preco justo cash-and-carry (IBOV           |
//|     capitalizado ao DI menos aluguel da carteira).               |
//|  2) Regime de mercado (Monitor_Regime): score UP/DOWN/RANGE/     |
//|     EXHAUST, estrutura, vies do dia, VWAP/OBV/EMAs, dominante    |
//|     multi-timeframe, JumpL de Lee-Mykland e eficiencia.          |
//|                                                                  |
//| A linha DECISAO resume a leitura e tem guarda de conflito: se    |
//| o regime aponta um lado mas breadth/alinhamento/vies apontam     |
//| o outro, a decisao vira CONFLITO em vez de recomendar contra     |
//| o fluxo. A linha EXTERNO (WDO$/WSP$) separa vento externo de     |
//| fluxo interno.                                                   |
//|                                                                  |
//| Instalacao: este arquivo em MQL5/Indicators/ (ou Experts/) e     |
//| a pasta Include/IBOVFlow/ com os 17 modulos .mqh em              |
//| MQL5/Include/IBOVFlow/. Compile no MetaEditor (F7).              |
//| Requer os simbolos das acoes do Ibovespa no Market Watch.        |
//+------------------------------------------------------------------+
#property copyright "IBOV Internal Flow Engine"
#property version   "1.26"
#property strict

#include <IBOVFlow\Types.mqh>
#include <IBOVFlow\DataCollector.mqh>
#include <IBOVFlow\IbovWeights.mqh>
#include <IBOVFlow\ContributionEngine.mqh>
#include <IBOVFlow\SyntheticIbov.mqh>
#include <IBOVFlow\SpreadEngine.mqh>
#include <IBOVFlow\SectorEngine.mqh>
#include <IBOVFlow\BreadthEngine.mqh>
#include <IBOVFlow\MacroEngine.mqh>
#include <IBOVFlow\AlertEngine.mqh>
#include <IBOVFlow\CorrelationEngine.mqh>
#include <IBOVFlow\SnapshotLogger.mqh>
#include <IBOVFlow\DatabaseLogger.mqh>
#include <IBOVFlow\Dashboard.mqh>
#include <IBOVFlow\CashCarry.mqh>
#include <IBOVFlow\VerdictEngine.mqh>
#include <IBOVFlow\RegimeEngine.mqh>

//--- inputs: simbolos, arquivos de pesos/setores, refresh e cash-and-carry
input string   InpWinSymbol           = "WIN$";
input string   InpIbovSymbol          = "IBOV";
input string   InpWeightsFile         = "ibov_weights.csv";
input string   InpSectorsFile         = "sectors.csv";
input bool     InpFallbackEmbedded    = true;
input double   InpIndexLevel          = 130000.0;

enum ENUM_PIPELINE_REFRESH
{
   PIPE_REFRESH_NEW_BAR = 0,   // so na virada do candle (InpCalcTimeframe)
   PIPE_REFRESH_SECONDS = 1    // a cada N segundos (live e tester)
};
input ENUM_PIPELINE_REFRESH InpPipelineRefresh = PIPE_REFRESH_SECONDS;
input int      InpRefreshSeconds      = 2;         // intervalo se PIPE_REFRESH_SECONDS
input int      InpSpreadWindow        = 60;
input bool     InpShowDashboard       = true;      // painel grafico (live e tester)
input int      InpDashboardRedrawSec  = 2;
input bool     InpShowCommentInTester = false;   // Comment extra no tester (se painel OFF)
input bool     InpAutoLiteTester      = true;    // otimiza dados no tester (nao desliga painel)
input int      InpTesterMaxSymbols    = 30;      // 0=todos (pesado no visual)
input bool     InpExtendedBreadth     = false;
input ENUM_TIMEFRAMES InpCalcTimeframe = PERIOD_CURRENT;
input int      InpCorrWindow          = 60;
input string   InpMacroSymbols        = "WDO$,WSP$";
input double   InpAnnualRatePct       = 14.5;      // taxa fallback se s/ DI
input double   InpRentalRatePct       = 0.6;       // H3 aluguel carteira (% a.a.)
input string   InpDISymbol            = "DI1F27";  // Símbolo do DI para a curva
input bool     InpUseCashCarry        = true;      // formula cash_dde.xlsm
input bool     InpLogSnapshots        = false;
input bool     InpAlertRegime         = false;     // alerta sonoro na mudanca de regime
input string   InpLogFile             = "ibov_flow_log.csv";

//--- runtime
bool             g_tester_mode     = false;
bool             g_visual_tester   = false;
bool             g_use_graphic_ui  = true;
bool             g_use_comment_ui  = false;
ENUM_TIMEFRAMES  g_calc_tf         = PERIOD_M1;
FlowSnapshot     g_last_snap;
bool             g_snap_ready      = false;
datetime         g_last_calc_bar   = 0;
ulong            g_last_ui_ms      = 0;
int              g_pipeline_runs   = 0;

CDataCollector       g_data;
CIbovWeights         g_weights;
CContributionEngine  g_contrib;
CSyntheticIbov       g_synthetic;
CSpreadEngine        g_spread;
CSectorEngine        g_sectors;
CBreadthEngine       g_breadth;
CMacroEngine         g_macro;
CAlertEngine         g_alerts;
CCorrelationEngine   g_corr;
CSnapshotLogger      g_logger;
CDatabaseLogger      g_db_logger;
CDashboard           g_dashboard;
CCashCarry           g_cashcarry;
CVerdictEngine       g_verdict;
CRegimeEngine        g_regime;
string               g_verdict_text = "";

bool IsTesterEnvironment()  { return (MQLInfoInteger(MQL_TESTER) != 0); }
bool IsVisualTester()       { return (MQLInfoInteger(MQL_VISUAL_MODE) != 0); }

// Ajusta o perfil de desempenho (tester visual x live): limita simbolos e UI grafica
void ApplyPerformanceProfile()
{
   g_tester_mode    = IsTesterEnvironment();
   g_visual_tester  = IsVisualTester();

   g_use_graphic_ui = InpShowDashboard;

   if(g_tester_mode && InpAutoLiteTester)
   {
      g_use_comment_ui  = InpShowCommentInTester && !g_use_graphic_ui;
      g_data.SetAddToMarketWatch(false);
      g_data.SetFastD1Open(true);
      g_breadth.SetExtendedMetrics(InpExtendedBreadth && !g_visual_tester);

      if(g_use_graphic_ui && InpTesterMaxSymbols == 0)
         Print("IBOVFlow: InpTesterMaxSymbols=0 no visual pode travar; use 20-30.");
   }
   else
   {
      g_use_comment_ui  = false;
      g_data.SetAddToMarketWatch(true);
      g_data.SetFastD1Open(false);
      g_breadth.SetExtendedMetrics(InpExtendedBreadth);
   }

   g_calc_tf = InpCalcTimeframe;
   if(g_calc_tf == PERIOD_CURRENT)
      g_calc_tf = (ENUM_TIMEFRAMES)_Period;

   if(g_visual_tester && g_calc_tf < PERIOD_M5)
      g_calc_tf = PERIOD_M5;

   g_dashboard.SetRedrawInterval(MathMax(1, InpDashboardRedrawSec));
   g_corr.SetWindow(InpCorrWindow);
   g_corr.SetTimeframe(PERIOD_M5);

   PrintFormat("IBOVFlow v1.24 | panel=%s | refresh=%s %ds | data_lite=%s",
               g_use_graphic_ui ? "ON" : "OFF",
               (InpPipelineRefresh == PIPE_REFRESH_SECONDS) ? "timer" : "bar",
               InpRefreshSeconds,
               (g_tester_mode && InpAutoLiteTester) ? "ON" : "OFF");
}

// Monta a lista de acoes do Ibovespa a acompanhar (pesos embutidos ou CSV)
bool BuildSymbolList(string &list[])
{
   string portfolio[];
   g_weights.SymbolsToArray(portfolio);

   int n = ArraySize(portfolio) + 2;
   ArrayResize(list, n);
   int k = 0;
   list[k++] = InpWinSymbol;
   list[k++] = InpIbovSymbol;
   for(int i = 0; i < ArraySize(portfolio); i++)
      list[k++] = portfolio[i];
   return true;
}

// Separa InpMacroSymbols ("WDO$,WSP$") na lista da linha EXTERNO
void ParseMacroSymbols(string &out[])
{
   string parts[];
   int n = StringSplit(InpMacroSymbols, ',', parts);
   ArrayResize(out, 0);
   for(int i = 0; i < n; i++)
   {
      StringTrimLeft(parts[i]);
      StringTrimRight(parts[i]);
      if(parts[i] == "") continue;
      int idx = ArraySize(out);
      ArrayResize(out, idx + 1);
      out[idx] = parts[i];
   }
}


//--- v1.24: removidos CalcRegime/CalcJumpL mortos (regime vivo = CRegimeEngine::Evaluate)

//--- v1.11: energia, eficiencia, fase, ajuste + alerta de regime/vies
string g_regime_ant="";
// Extras do veredito: fase da sessao, distancia do ajuste em ATR e alerta de mudanca de regime
void CalcExtras(const string sym,string regime,double score,double atr,string &fase,double &distAjusteATR){
 // v1.24: eficiencia e ATR vem do RegimeState (rates ja carregados la);
 // aqui nao ha mais CopyRates nem handle de ATR criado a cada ciclo.
 MqlDateTime dt;TimeToStruct(TimeCurrent(),dt);int hm=dt.hour*60+dt.min;
 fase=hm<630?"ABERTURA":hm<720?"MANHA":hm<900?"MEIO-DIA":hm<1020?"TARDE":"FECHAMENTO";
 double ajuste=iClose(sym,PERIOD_D1,1);
 double atual=iClose(sym,PERIOD_M15,0);
 distAjusteATR=(atr>0&&ajuste>0&&atual>0)?(atual-ajuste)/atr:0;
 if(regime!=g_regime_ant&&g_regime_ant!=""){
   string vies=regime=="UP"?"vies comprador: filtrar vendas":regime=="DOWN"?"vies vendedor: filtrar compras":
               regime=="EXHAUST"?"exaustao: nao perseguir, aguardar reversao":"range: operar extremos/VWAP";
   if(InpAlertRegime) Alert("REGIME ",regime," score ",DoubleToString(score,0)," | ",vies," | fase ",fase);
   Print("REGIME ",regime," | ",vies);
 }
 g_regime_ant=regime;
}

// Preenche o snapshot completo: fluxo interno, regime, veredito, decisao e externo
void FillSnapshot(FlowSnapshot &snap)
{
   ZeroMemory(snap);
   snap.time = TimeCurrent();

   MarketSnapshot win, ibov;
   g_data.GetSnapshot(InpWinSymbol, win);
   g_data.GetSnapshot(InpIbovSymbol, ibov);

   snap.win_last               = win.last;
   snap.ibov_cash_level        = ibov.last;
   snap.ibov_real              = (ibov.last > 0) ? ibov.return_pct * 100.0 : 0.0;
   snap.ibov_synthetic_pct     = g_synthetic.SyntheticReturnPct();
   snap.ibov_divergence_pct    = g_synthetic.DivergencePct();
   snap.win_premium_pts        = win.last - ibov.last;
   snap.corr_win_ibov          = g_corr.RollingCorrelation(InpWinSymbol, InpIbovSymbol);

   ZeroMemory(snap.cash_carry);
   snap.win_days_to_expiry     = 0;
   snap.win_carry_theory_pts   = 0.0;
   snap.win_carry_residual_pts = snap.win_premium_pts;

   if(InpUseCashCarry && ibov.last > 0.0)
   {
      if(g_cashcarry.Compute(InpWinSymbol, ibov.last, win.last, snap.cash_carry))
      {
         snap.win_days_to_expiry     = (int)snap.cash_carry.du;
         snap.win_carry_theory_pts   = snap.cash_carry.juros_pts;
         snap.win_carry_residual_pts = snap.cash_carry.diff_plus_rental;
      }
   }

   g_spread.GetState(snap.spread);
   g_breadth.GetState(snap.breadth);

   ContributionRow tops[], drags[];
   g_contrib.TopContributors(5, tops);
   g_contrib.TopDraggers(5, drags);

   snap.contributor_count = MathMin(5, ArraySize(tops));
   for(int i = 0; i < snap.contributor_count; i++)
      snap.top_contributors[i] = tops[i];

   snap.dragger_count = MathMin(5, ArraySize(drags));
   for(int i = 0; i < snap.dragger_count; i++)
      snap.top_draggers[i] = drags[i];

   snap.sector_count = g_sectors.Count();
   for(int s = 0; s < snap.sector_count && s < IBOVFLOW_MAX_SECTORS; s++)
      g_sectors.Get(s, snap.sectors[s]);

   //--- v1.09: veredito regime(qualidade) x preco justo
   {
      ContributionRow all[]; g_contrib.TopContributors(90, all);
      double hhi = g_verdict.HHI(all, ArraySize(all));
      double zDiff = g_verdict.ZScoreDiff(snap.win_carry_residual_pts);
      double bpct = (snap.breadth.advancing+snap.breadth.declining>0)
                    ? 100.0*snap.breadth.advancing/(snap.breadth.advancing+snap.breadth.declining) : 50;
      RegimeState rs = g_regime.Evaluate(InpWinSymbol);
      string regime = rs.regime; double score = rs.score; double jumpL = rs.jumpL;
      VerdictState v = g_verdict.Evaluate(regime, score, snap.breadth, hhi, zDiff);
      double efic=rs.eficiencia; string fase; double dAj;
      CalcExtras(InpWinSymbol, regime, score, rs.atr, fase, dAj);
      snap.verdict_text = v.text; g_verdict_text = v.text + StringFormat(" | %s | vies %s | alinh %.0f%% (%d+/%d-) | JumpL %.1f | efic %.2f | %s | ajuste %+.1fATR", rs.estrutura, rs.vies, rs.alinhamento, rs.domPos, rs.domNeg, jumpL, efic, fase, dAj);
      snap.verdict_text = g_verdict_text;
      snap.decision_text = (regime=="UP") ? "DECISAO: priorizar compras; nao vender contra fluxo" :
                           (regime=="DOWN") ? "DECISAO: priorizar vendas; nao comprar contra fluxo" :
                           (regime=="EXHAUST") ? "DECISAO: nao perseguir; aguardar reversao" :
                                                 "DECISAO: range; extremos/VWAP, lote menor";
      // v1.24: conflito tambem quando breadth/alinhamento MTF contradizem o regime
      // (bpct era calculado e nao usado; no print de 13/12 breadth era 19% contra UP)
      if((regime=="UP"  &&((rs.vies=="VENDEDOR"&&rs.distVwapATR<-1.0)||bpct<35.0||rs.weighted<-0.20))||
         (regime=="DOWN"&&((rs.vies=="COMPRADOR"&&rs.distVwapATR>1.0)||bpct>65.0||rs.weighted>0.20)))
         snap.decision_text="DECISAO: CONFLITO regime x fluxo; aguardar alinhamento";
{
         string parts[]; int np=StringSplit(InpMacroSymbols,',',parts); string mt="EXTERNO:";
         for(int i=0;i<np;i++){StringTrimLeft(parts[i]);StringTrimRight(parts[i]);
            double o=iOpen(parts[i],PERIOD_D1,0),c=SymbolInfoDouble(parts[i],SYMBOL_LAST);
            if(o>0&&c>0) mt+=StringFormat(" %s %+.2f%% |",parts[i],(c/o-1)*100);}
         snap.macro_text=mt;
      }
            snap.regime_text = StringFormat("%s score %.0f | %s", regime, score, rs.estrutura);
      snap.regime_lines=6;
      color cUp=clrLime,cDn=clrOrangeRed,cNeu=clrYellow;
      snap.regime_title_color=(regime=="UP")?cUp:(regime=="DOWN")?cDn:cNeu;
      snap.regime_cor1[0]=cNeu; snap.regime_cor2[0]=rs.distVwapATR>=0?cUp:cDn;
      snap.regime_cor1[1]=rs.obvState=="UP"?cUp:rs.obvState=="DOWN"?cDn:cNeu;
      snap.regime_cor2[1]=StringFind(rs.estrutura,"ACIMA")>=0?cUp:StringFind(rs.estrutura,"ABAIXO")>=0?cDn:cNeu;
      snap.regime_cor1[2]=rs.vies=="COMPRADOR"?cUp:rs.vies=="VENDEDOR"?cDn:cNeu;
      snap.regime_cor2[2]=StringFind(rs.precoVwap,"ACIMA")>=0?cUp:cDn;
      snap.regime_cor1[3]=StringFind(rs.fluxoEMAs,"ALTA")>=0?cUp:StringFind(rs.fluxoEMAs,"BAIXA")>=0?cDn:cNeu;
      snap.regime_cor2[3]=StringFind(rs.rangeDia,"MAXIMA")>=0?cUp:StringFind(rs.rangeDia,"MINIMA")>=0?cDn:cNeu;
      snap.regime_cor1[4]=rs.exaustao=="NORMAL"?cNeu:clrOrange;
      snap.regime_cor2[4]=rs.vwapBand=="DENTRO 1ATR"?cNeu:clrOrange;
      snap.regime_cor1[5]=rs.domPos>rs.domNeg?cUp:rs.domNeg>rs.domPos?cDn:cNeu;
      snap.regime_cor2[5]=MathAbs(jumpL)>3?clrMagenta:cNeu;
      snap.regime_col1[0]=StringFormat("ADX %.0f  ATRnorm %.2f",rs.adx,rs.atrNorm);
      snap.regime_col2[0]=StringFormat("Dist VWAP %+.1f ATR",rs.distVwapATR);
      snap.regime_col1[1]="OBV "+rs.obvState;
      snap.regime_col2[1]="Estrutura "+rs.estrutura;
      snap.regime_col1[2]="Vies "+rs.vies+StringFormat(" %+.2f%%",rs.variacao);
      snap.regime_col2[2]=rs.precoVwap;
      snap.regime_col1[3]="EMAs "+rs.fluxoEMAs;
      snap.regime_col2[3]=rs.rangeDia;
      snap.regime_col1[4]="Exaustao "+rs.exaustao;
      snap.regime_col2[4]="VWAP band "+rs.vwapBand;
      snap.regime_col1[5]=StringFormat("Dominante %d+/%d- alinh %.0f%%",rs.domPos,rs.domNeg,rs.alinhamento);
      snap.regime_col2[5]=StringFormat("JumpL %.1f efic %.2f %s",jumpL,efic,fase);
      //--- v1.17: matriz dominante MTF + contributors/draggers/setores lado a lado
      snap.dom_matrix_ready=true;
      snap.dom_weighted=rs.weighted;
      for(int i=0;i<5;i++){snap.dom_prev[i]=rs.domPrev[i];snap.dom_curr[i]=rs.domCurr[i];
                            snap.dom_ema200_diff[i]=rs.ema200Diff[i];snap.dom_remain_sec[i]=rs.remainSec[i];}
   }
   g_alerts.Evaluate(snap, g_contrib);
   snap.alert_count = g_alerts.Count();
   for(int a = 0; a < snap.alert_count && a < IBOVFLOW_MAX_ALERTS; a++)
      g_alerts.Get(a, snap.alerts[a]);
}

// Versao texto do snapshot (Comment), usada sem painel grafico
string SnapshotToComment(const FlowSnapshot &snap)
{
   string top1 = "-", top2 = "-", top3 = "-";
   if(snap.contributor_count > 0)
      top1 = StringFormat("%s %+.0f", snap.top_contributors[0].symbol, snap.top_contributors[0].points);
   if(snap.contributor_count > 1)
      top2 = StringFormat("%s %+.0f", snap.top_contributors[1].symbol, snap.top_contributors[1].points);
   if(snap.contributor_count > 2)
      top3 = StringFormat("%s %+.0f", snap.top_contributors[2].symbol, snap.top_contributors[2].points);

   string drag1 = "-";
   if(snap.dragger_count > 0)
      drag1 = StringFormat("%s %+.0f", snap.top_draggers[0].symbol, snap.top_draggers[0].points);

   string sec1 = "-", sec2 = "-";
   if(snap.sector_count > 0)
      sec1 = StringFormat("%s %+.0f", snap.sectors[0].sector, snap.sectors[0].points);
   if(snap.sector_count > 1)
      sec2 = StringFormat("%s %+.0f", snap.sectors[1].sector, snap.sectors[1].points);

   string alert1 = "(none)";
   if(snap.alert_count > 0)
      alert1 = snap.alerts[0].message;

   return StringFormat(
      "IBOV INTERNAL FLOW  %s\nVEREDITO: %s\n"
      //"==========================================\n"
      "WIN Premium: %+.0f pts\n"
      "IBOV real/synth: %+.2f%% / %+.2f%% | div %+.2f%%\n"
      "Spread z: %+.2f | Corr: %.2f\n"
      "TOP: %s | %s | %s\n"
      "DRAG: %s\n"
      "SECTOR: %s | %s\n"
      "BREADTH: %d up / %d down | AD %+d\n"
      "ALERT: %s",
      TimeToString(snap.time, TIME_DATE|TIME_MINUTES), g_verdict_text,
      snap.win_premium_pts,
      snap.ibov_real, snap.ibov_synthetic_pct, snap.ibov_divergence_pct,
      snap.spread.z_score, snap.corr_win_ibov,
      top1, top2, top3,
      drag1,
      sec1, sec2,
      snap.breadth.advancing, snap.breadth.declining, snap.breadth.advance_decline,
      alert1
   );
}

// Pipeline principal: sincroniza o dia, atualiza Market Watch, calcula e publica
bool RunPipeline()
{
   // LOG PASSO 1: Sincronização do dia
   datetime d1 = iTime(InpWinSymbol, PERIOD_D1, 0);
   g_data.SyncSessionDay(d1);

   // LOG PASSO 2: Atualização do Market Watch das ações
   // Modificado: Se falhar, nós emitimos um aviso, mas NÃO paramos o robô (retornamos true para continuar)
   if(!g_data.UpdateAll())
   {
      static uint alertasDisparados = 0;
      if(alertasDisparados < 5) // Evita travar o terminal com logs repetitivos a cada 2 segundos
      {
         Print("IBOVFlow [AVISO]: g_data.UpdateAll() reportou falha em alguns ativos. Certifique-se de dar 'Mostrar Tudo' no Market Watch. Tentando ignorar falhas e continuar...");
         alertasDisparados++;
      }
      // NOTA: Removemos o "return false;" daqui para impedir o travamento e o "Abnormal termination"
   }

   // LOG PASSO 3: Cálculo da contribuição individual
   if(!g_contrib.Compute(g_data, g_weights, InpIndexLevel))
   {
      Print("IBOVFlow [ERRO Crítico]: Falha interna em g_contrib.Compute().");
      return false;
   }

   // LOG PASSO 4: Montagem do Ibov Sintético
   g_synthetic.Compute(g_contrib, g_data, InpIbovSymbol);

   // LOG PASSO 5: Captura das fotos de mercado de WIN e IBOV
   MarketSnapshot win, ibov;
   if(!g_data.GetSnapshot(InpWinSymbol, win) || !g_data.GetSnapshot(InpIbovSymbol, ibov))
   {
      Print("IBOVFlow [ERRO]: Não foi possível obter cotações de WIN$ ou IBOV.");
      return false;
   }

   // LOG PASSO 6: Motores secundários (Spread, Setores e Amplitude)
   g_spread.Update(win.last, ibov.last, g_synthetic.SyntheticReturnPct(), InpIndexLevel);
   g_sectors.Compute(g_contrib);
   g_breadth.Compute(g_data, g_weights);

   // LOG PASSO 7: Preenchimento do Snapshot Geral
   FillSnapshot(g_last_snap);
   g_snap_ready = true;
   g_pipeline_runs++;

   // LOG PASSO 8: Gravação de Logs em arquivo/banco
   if(InpLogSnapshots)
   {
      g_logger.Append(g_last_snap);
      g_db_logger.Append(g_last_snap);
   }

   return true;
}

// Desenha/atualiza o painel (ou o Comment) a partir do ultimo snapshot
void PublishUi(const bool force = false)
{
   if(!g_snap_ready)
   {
      Comment("IBOV Flow: aguardando primeiro calculo...");
      return;
   }

   if(g_use_comment_ui)
      Comment(SnapshotToComment(g_last_snap));
   else
      Comment("");

   if(g_use_graphic_ui)
      g_dashboard.Render(g_last_snap, force);
}

// True quando abriu um candle novo no timeframe de calculo
bool IsNewCalcBar()
{
   datetime bar_time = iTime(_Symbol, g_calc_tf, 0);
   if(bar_time <= 0)
      return false;
   if(bar_time == g_last_calc_bar)
      return false;
   g_last_calc_bar = bar_time;
   return true;
}

// Controla a cadencia de redesenho da UI
bool ShouldRefreshUi()
{
   ulong now = GetTickCount64();
   if(g_last_ui_ms == 0 || (now - g_last_ui_ms) >= 400)
   {
      g_last_ui_ms = now;
      return true;
   }
   return false;
}

// Recalcula na virada do candle quando o refresh e por barra
void ProcessTickOnNewBar()
{
   bool new_bar = IsNewCalcBar();
   bool first   = (g_pipeline_runs == 0);

   if(first || new_bar)
   {
      if(RunPipeline())
         PublishUi(first);
      return;
   }

   if(ShouldRefreshUi())
      PublishUi(false);
}

//+------------------------------------------------------------------+
// Inicializacao: valida simbolos, carrega pesos/setores, arma o timer
int OnInit()
{
   ApplyPerformanceProfile();

   g_weights.SetFiles(InpWeightsFile, InpSectorsFile);
   g_weights.SetAllowEmbeddedFallback(InpFallbackEmbedded);
   if(!g_weights.Load())
   {
      Print("IBOVFlowEngine: failed to load portfolio weights.");
      return INIT_FAILED;
   }

   if(g_tester_mode && InpAutoLiteTester && InpTesterMaxSymbols > 0)
      g_weights.TrimToTopByWeight(InpTesterMaxSymbols);

   string symbols[];
   BuildSymbolList(symbols);
   g_data.Init(symbols);

   g_data.AddSymbol(InpWinSymbol, true);
   g_data.AddSymbol(InpIbovSymbol, true);

   if(!g_tester_mode)
   {
      string macro[];
      ParseMacroSymbols(macro);
      g_macro.SetSymbols(macro);
      for(int i = 0; i < ArraySize(macro); i++)
         g_data.AddSymbol(macro[i], true);
   }

   g_spread.SetWindow(InpSpreadWindow);
   g_cashcarry.SetFlatRatePct(InpAnnualRatePct);
   g_cashcarry.SetRentalRatePct(InpRentalRatePct);
   g_cashcarry.SetDISymbol(InpDISymbol);
   if(InpDISymbol != "") g_data.AddSymbol(InpDISymbol, true);
   g_logger.SetFilename(InpLogFile);

   if(g_use_graphic_ui)
      g_dashboard.Init();
   else
      CDashboard::PurgeAll(0);

   if(InpPipelineRefresh == PIPE_REFRESH_SECONDS)
      EventSetTimer(MathMax(1, InpRefreshSeconds));

   g_last_calc_bar = 0;
   g_last_ui_ms    = 0;
   Comment(g_use_graphic_ui ? "IBOV Flow: carregando painel..." : "IBOV Flow: aguardando 1o tick...");

   Print("IBOVFlowEngine v1.24 | graphic=", g_use_graphic_ui,
         " | refresh=", (InpPipelineRefresh == PIPE_REFRESH_SECONDS) ? "seconds" : "bar",
         " | weights=", g_weights.Count());
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
// Limpeza: mata o timer e remove os objetos do painel
void OnDeinit(const int reason)
{
   EventKillTimer();
   if(g_use_graphic_ui)
      g_dashboard.Destroy();
   else
      CDashboard::PurgeAll(0);
   Comment("");
}

//+------------------------------------------------------------------+
// Refresh periodico (padrao 2s): roda o pipeline sem depender de tick
void OnTimer()
{
   if(InpPipelineRefresh != PIPE_REFRESH_SECONDS)
      return;

   if(RunPipeline())
      PublishUi(false);
}

//+------------------------------------------------------------------+
// Tick: so recalcula em barra nova, conforme o modo de refresh
void OnTick()
{
   if(InpPipelineRefresh == PIPE_REFRESH_NEW_BAR)
      ProcessTickOnNewBar();
   else if(g_pipeline_runs == 0)
   {
      if(RunPipeline())
         PublishUi(true);
   }
}

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_KEYDOWN && lparam == 'R')
   {
      if(g_weights.Reload())
      {
         if(g_tester_mode && InpAutoLiteTester && InpTesterMaxSymbols > 0)
            g_weights.TrimToTopByWeight(InpTesterMaxSymbols);

         string symbols[];
         BuildSymbolList(symbols);
         for(int i = 0; i < ArraySize(symbols); i++)
            g_data.AddSymbol(symbols[i], false);
         g_data.ResetSessionOpens();
         g_last_calc_bar = 0;
         Print("IBOVFlow: weights reloaded (R).");
      }
   }
}
