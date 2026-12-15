//+------------------------------------------------------------------+
//| VerdictEngine.mqh - veredito regime x qualidade x preco justo    |
//| Entradas: score/regime (Monitor v6), breadth+concentracao        |
//| (IBOVFlow), z-score do diff cash-and-carry. Saida: frase + vies. |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_VERDICT_ENGINE_MQH
#define IBOVFLOW_VERDICT_ENGINE_MQH
#include <IBOVFlow\Types.mqh>

struct VerdictState
{
   string text;
   int    bias;       // +1 comprador, -1 vendedor, 0 neutro
   double conviction; // 0-100
};

class CVerdictEngine
{
private:
   double m_hist[]; int m_count;
   void Push(double v){ if(m_count>=480){for(int i=1;i<m_count;i++)m_hist[i-1]=m_hist[i];m_count--;} ArrayResize(m_hist,m_count+1); m_hist[m_count++]=v; }
public:
   CVerdictEngine():m_count(0){}
   // z-score rolante do diff (WIN - justo + aluguel), janela 240 amostras
   double ZScoreDiff(double diff)
   {
      Push(diff);
      int use=MathMin(240,m_count); if(use<30) return 0;
      double mean=0; for(int i=m_count-use;i<m_count;i++)mean+=m_hist[i]; mean/=use;
      double var=0; for(int i=m_count-use;i<m_count;i++){double d=m_hist[i]-mean;var+=d*d;}
      double sd=MathSqrt(var/(use-1));
      return sd>0?(diff-mean)/sd:0;
   }
   // concentracao HHI das contribuicoes (0-1; >0.25 = concentrado)
   double HHI(const ContributionRow &rows[],int n)
   {
      double tot=0; for(int i=0;i<n;i++)tot+=MathAbs(rows[i].points);
      if(tot<=0)return 0; double h=0;
      for(int i=0;i<n;i++){double s=MathAbs(rows[i].points)/tot;h+=s*s;}
      return h;
   }
   VerdictState Evaluate(string regime,double score,const BreadthState &br,double hhi,double zDiff)
   {
      VerdictState v; v.bias=0; v.conviction=score;
      double breadthPct=(br.advancing+br.declining>0)?100.0*br.advancing/(br.advancing+br.declining):50;
      string qualidade=(hhi>0.25)?"concentrado":(breadthPct>60||breadthPct<40)?"breadth larga":"breadth mista";
      string preco=(zDiff>1.5)?"WIN caro vs justo":(zDiff<-1.5)?"WIN barato vs justo":"preco justo";
      if(regime=="UP")v.bias=1; else if(regime=="DOWN")v.bias=-1;
      if(hhi>0.25)v.conviction*=0.7;
      if(v.bias>0&&zDiff>1.5)v.conviction*=0.75;
      if(v.bias<0&&zDiff<-1.5)v.conviction*=0.75;
      v.text=StringFormat("%s score %.0f | %s (%.0f%% altas) | %s (z=%.1f) | conviccao %.0f",
                          regime,score,qualidade,breadthPct,preco,zDiff,v.conviction);
      return v;
   }
};
#endif
