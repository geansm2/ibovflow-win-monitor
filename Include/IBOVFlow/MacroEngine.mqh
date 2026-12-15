//+------------------------------------------------------------------+
//| MacroEngine.mqh - external assets (Phase 2+)                     |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_MACRO_ENGINE_MQH
#define IBOVFLOW_MACRO_ENGINE_MQH

#include <IBOVFlow\DataCollector.mqh>

class CMacroEngine
{
private:
   string            m_symbols[];

public:
   void              SetSymbols(const string &syms[])
   {
      ArrayResize(m_symbols, ArraySize(syms));
      for(int i = 0; i < ArraySize(syms); i++)
         m_symbols[i] = syms[i];
   }

   double            ExternalPressurePct(CDataCollector &data)
   {
      if(ArraySize(m_symbols) == 0)
         return 0.0;

      double sum = 0.0;
      int n = 0;
      for(int i = 0; i < ArraySize(m_symbols); i++)
      {
         MarketSnapshot s;
         if(data.GetSnapshot(m_symbols[i], s))
         {
            sum += s.return_pct * 100.0;
            n++;
         }
      }
      return (n > 0) ? sum / n : 0.0;
   }
};

#endif // IBOVFLOW_MACRO_ENGINE_MQH
