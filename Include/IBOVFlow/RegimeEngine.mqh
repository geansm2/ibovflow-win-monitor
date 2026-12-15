// RegimeEngine.mqh — extraido do Monitor_Regime v5/v6 do autor
// Regime+score, estrutura, vies diario, dominante MTF, alinhamento
#ifndef IBOVFLOW_REGIME_ENGINE_MQH
#define IBOVFLOW_REGIME_ENGINE_MQH
struct RegimeState{string regime;double score;string estrutura;string vies;double alinhamento;int domPos;int domNeg;double jumpL;
 int domPrev[5];int domCurr[5];double ema200Diff[5];int remainSec[5];double weighted;
 double adx;double atr;double eficiencia;double atrNorm;string obvState;double distVwapATR;string precoVwap;string rangeDia;double variacao;string fluxoEMAs;string exaustao;string vwapBand;string contexto;};
class CRegimeEngine{
public:
 double JumpL(const string sym){MqlRates r[];int n=CopyRates(sym,PERIOD_M15,0,60,r);if(n<45)return 0;const double mu=MathSqrt(2.0/M_PI);double s=0;for(int j=n-40;j<n-1;j++)s+=MathAbs(MathLog(r[j].close/r[j-1].close))*MathAbs(MathLog(r[j-1].close/r[j-2].close));double sig=MathSqrt(s/39/(mu*mu));return sig>0?MathLog(r[n-2].close/r[n-3].close)/sig:0;}
 // 2=dominante+, 1=neutro+, -1=neutro-, -2=dominante-, 0=sem dados (igual ao Monitor_Regime)
 int DomState(const string sym,ENUM_TIMEFRAMES tf,const int shift=0){MqlRates r[];ArraySetAsSeries(r,true);if(CopyRates(sym,tf,shift,2,r)<2)return 0;if(r[0].close>r[0].open&&r[0].close>r[1].high)return 2;if(r[0].close<r[0].open&&r[0].close<r[1].low)return -2;return (r[0].close>=r[0].open)?1:-1;}
 int    m_ema200[5];
 int    m_hADX,m_hATR,m_hOBV,m_hEMA9,m_hEMA20,m_hEMA50; // v1.24: handles em cache (antes criados/destruidos a cada ciclo de 2s)
 string m_emaSym;
 CRegimeEngine(){m_emaSym="";for(int i=0;i<5;i++)m_ema200[i]=INVALID_HANDLE;
  m_hADX=m_hATR=m_hOBV=m_hEMA9=m_hEMA20=m_hEMA50=INVALID_HANDLE;}
 void ReleaseHandles(){for(int i=0;i<5;i++){if(m_ema200[i]!=INVALID_HANDLE)IndicatorRelease(m_ema200[i]);m_ema200[i]=INVALID_HANDLE;}
  if(m_hADX!=INVALID_HANDLE)IndicatorRelease(m_hADX);   m_hADX=INVALID_HANDLE;
  if(m_hATR!=INVALID_HANDLE)IndicatorRelease(m_hATR);   m_hATR=INVALID_HANDLE;
  if(m_hOBV!=INVALID_HANDLE)IndicatorRelease(m_hOBV);   m_hOBV=INVALID_HANDLE;
  if(m_hEMA9!=INVALID_HANDLE)IndicatorRelease(m_hEMA9); m_hEMA9=INVALID_HANDLE;
  if(m_hEMA20!=INVALID_HANDLE)IndicatorRelease(m_hEMA20);m_hEMA20=INVALID_HANDLE;
  if(m_hEMA50!=INVALID_HANDLE)IndicatorRelease(m_hEMA50);m_hEMA50=INVALID_HANDLE;}
 ~CRegimeEngine(){ReleaseHandles();}
 RegimeState Evaluate(const string sym){
  RegimeState st;st.domPos=0;st.domNeg=0;
  ENUM_TIMEFRAMES tfs[]={PERIOD_D1,PERIOD_H1,PERIOD_M15,PERIOD_M5,PERIOD_M2};
  double pesos[]={0.35,0.25,0.20,0.12,0.08}; // mesmos pesos do Monitor_Regime
  if(m_emaSym!=sym){ReleaseHandles();
   for(int i=0;i<5;i++)m_ema200[i]=iMA(sym,tfs[i],200,0,MODE_EMA,PRICE_CLOSE);
   m_hADX=iADX(sym,PERIOD_M15,14);m_hATR=iATR(sym,PERIOD_M15,14);m_hOBV=iOBV(sym,PERIOD_M15,VOLUME_REAL);
   m_hEMA9=iMA(sym,PERIOD_M15,9,0,MODE_EMA,PRICE_CLOSE);
   m_hEMA20=iMA(sym,PERIOD_M15,20,0,MODE_EMA,PRICE_CLOSE);
   m_hEMA50=iMA(sym,PERIOD_M15,50,0,MODE_EMA,PRICE_CLOSE);
   m_emaSym=sym;}
  double bid=SymbolInfoDouble(sym,SYMBOL_BID);
  st.weighted=0;
  for(int i=0;i<5;i++){
   st.domPrev[i]=DomState(sym,tfs[i],1);
   st.domCurr[i]=DomState(sym,tfs[i],0);
   if(st.domPrev[i]==2){st.domPos++;st.weighted+=pesos[i];}
   else if(st.domPrev[i]==-2){st.domNeg++;st.weighted-=pesos[i];}
   if(st.domCurr[i]==2)st.weighted+=pesos[i]*0.5;
   else if(st.domCurr[i]==-2)st.weighted-=pesos[i]*0.5;
   double eb[];ArraySetAsSeries(eb,true);
   st.ema200Diff[i]=(m_ema200[i]!=INVALID_HANDLE&&CopyBuffer(m_ema200[i],0,0,1,eb)>0)?bid-eb[0]:0;
   datetime ini=iTime(sym,tfs[i],0);
   st.remainSec[i]=(ini>0)?(int)MathMax(0,ini+PeriodSeconds(tfs[i])-TimeCurrent()):0;
  }
  st.alinhamento=100.0*MathMax(st.domPos,st.domNeg)/5.0;
  double adx[],atr[],obv[];ArraySetAsSeries(adx,true);ArraySetAsSeries(atr,true);ArraySetAsSeries(obv,true);
  if(m_hADX!=INVALID_HANDLE)CopyBuffer(m_hADX,0,0,2,adx);
  if(m_hATR!=INVALID_HANDLE)CopyBuffer(m_hATR,0,0,14,atr);
  if(m_hOBV!=INVALID_HANDLE)CopyBuffer(m_hOBV,0,0,8,obv);
  MqlRates r[];int n=CopyRates(sym,PERIOD_M15,0,60,r);
  // v1.24: sem dados suficientes nao acessa indice invalido; devolve neutro
  if(n<45||ArraySize(adx)<1||ArraySize(atr)<1||ArraySize(obv)<6){
   st.regime="RANGE";st.score=0;st.estrutura="SEM DADOS";st.vies="NEUTRO";st.jumpL=0;
   st.adx=0;st.atr=0;st.eficiencia=0;st.atrNorm=1.0;st.distVwapATR=0;st.variacao=0;
   st.obvState="FLAT";st.precoVwap="SEM DADOS";st.rangeDia="MEIO DO RANGE";
   st.fluxoEMAs="CRUZADAS";st.exaustao="NORMAL";st.vwapBand="DENTRO 1ATR";
   st.contexto="SEM DADOS";return st;}
  double pv=0,vv=0;datetime hoje=TimeCurrent()-(TimeCurrent()%86400);
  for(int i=0;i<n;i++)if(r[i].time>=hoje){double tp=(r[i].high+r[i].low+r[i].close)/3;double v=(double)r[i].real_volume;if(v<=0)v=(double)r[i].tick_volume;pv+=tp*v;vv+=v;}
  double vwap=vv>0?pv/vv:r[n-1].close;
  double distATR=atr[0]>0?(r[n-1].close-vwap)/atr[0]:0;
  double slope=obv[0]-obv[5];
  st.estrutura=r[n-1].close>r[n-2].high?"ACIMA DA MAXIMA":r[n-1].close<r[n-2].low?"ABAIXO DA MINIMA":"INSIDE";
  double sUp=0,sDn=0,sRg=0,sEx=0;double adxN=MathMin(adx[0]/40.0,1.0);
  if(r[n-1].close>vwap)sUp+=35*adxN;else sDn+=35*adxN;
  if(st.estrutura=="ACIMA DA MAXIMA")sUp+=25;else if(st.estrutura=="ABAIXO DA MINIMA")sDn+=25;
  if(slope>0)sUp+=25;else if(slope<0)sDn+=25;
  sUp+=st.domPos*3;sDn+=st.domNeg*3;
  if(MathAbs(distATR)<0.5)sRg+=50*(1-adxN)+25;
  st.jumpL=JumpL(sym);
  if(MathAbs(distATR)>2.0&&((distATR>0)!=(slope>0)))sEx+=55;
  if(MathAbs(st.jumpL)>3)sEx+=30;
  st.regime="RANGE";st.score=sRg;
  if(sUp>st.score){st.regime="UP";st.score=sUp;}
  if(sDn>st.score){st.regime="DOWN";st.score=sDn;}
  if(sEx>st.score){st.regime="EXHAUST";st.score=sEx;}
  double varDia=iOpen(sym,PERIOD_D1,0)>0?(r[n-1].close/iOpen(sym,PERIOD_D1,0)-1)*100:0;
  st.vies=varDia>0.3?"COMPRADOR":varDia<-0.3?"VENDEDOR":"NEUTRO";
  st.adx=adx[0]; st.atr=atr[0];
  {double caminho=0;for(int i=n-20;i<n;i++)caminho+=MathAbs(r[i].close-r[i-1].close);
   st.eficiencia=caminho>0?MathAbs(r[n-1].close-r[n-21].close)/caminho:0;}
  st.atrNorm=(ArraySize(atr)>13&&atr[13]>0)?atr[0]/atr[13]:1.0; st.distVwapATR=distATR; st.variacao=varDia;
  st.obvState=(MathAbs(distATR)>1.2&&((distATR>0)!=(slope>0)))?"DIVERGENCE":slope>10?"UP":slope<-10?"DOWN":"FLAT";
  st.precoVwap=r[n-1].close>vwap?"ACIMA DA VWAP":"ABAIXO DA VWAP";
  double dh=iHigh(sym,PERIOD_D1,0),dl=iLow(sym,PERIOD_D1,0);
  double pos=(dh>dl)?(r[n-1].close-dl)/(dh-dl):0.5;
  st.rangeDia=pos>0.85?"PERTO DA MAXIMA":pos<0.15?"PERTO DA MINIMA":"MEIO DO RANGE";
  double e9[],e20[],e50[];ArraySetAsSeries(e9,true);ArraySetAsSeries(e20,true);ArraySetAsSeries(e50,true);
  if(m_hEMA9!=INVALID_HANDLE)CopyBuffer(m_hEMA9,0,0,1,e9);
  if(m_hEMA20!=INVALID_HANDLE)CopyBuffer(m_hEMA20,0,0,1,e20);
  if(m_hEMA50!=INVALID_HANDLE)CopyBuffer(m_hEMA50,0,0,1,e50);
  st.fluxoEMAs=(ArraySize(e9)>0&&ArraySize(e20)>0&&ArraySize(e50)>0&&e9[0]>e20[0]&&e20[0]>e50[0])?"ALINHADAS ALTA":
               (ArraySize(e9)>0&&ArraySize(e20)>0&&ArraySize(e50)>0&&e9[0]<e20[0]&&e20[0]<e50[0])?"ALINHADAS BAIXA":"CRUZADAS";
  st.exaustao=MathAbs(distATR)>2?"EXTREMA":MathAbs(distATR)>1.2?"ELEVADA":"NORMAL";
  st.vwapBand=MathAbs(distATR)>2?"FORA 2ATR":MathAbs(distATR)>1?"1-2 ATR":"DENTRO 1ATR";
  st.contexto=st.precoVwap+" | "+st.rangeDia;
  if(st.regime=="RANGE")st.contexto="CONSOLIDACAO | "+st.contexto;
  if(st.estrutura=="ACIMA DA MAXIMA")st.contexto="ROMPENDO MAXIMA | "+st.contexto;
  if(st.estrutura=="ABAIXO DA MINIMA")st.contexto="PERDENDO MINIMA | "+st.contexto;
  return st;
 }
};
#endif
