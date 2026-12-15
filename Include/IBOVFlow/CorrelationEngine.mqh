//+------------------------------------------------------------------+
//| CorrelationEngine.mqh - rolling Pearson correlation              |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_CORRELATION_ENGINE_MQH
#define IBOVFLOW_CORRELATION_ENGINE_MQH

class CCorrelationEngine
{
private:
   int               m_window;
   ENUM_TIMEFRAMES   m_tf;

   double            Pearson(const double &x[], const double &y[], const int n)
   {
      if(n < 3)
         return 0.0;

      double sx = 0, sy = 0, sxx = 0, syy = 0, sxy = 0;
      for(int i = 0; i < n; i++)
      {
         sx  += x[i];
         sy  += y[i];
         sxx += x[i] * x[i];
         syy += y[i] * y[i];
         sxy += x[i] * y[i];
      }
      double den = MathSqrt((n * sxx - sx * sx) * (n * syy - sy * sy));
      if(den <= 0.0)
         return 0.0;
      return (n * sxy - sx * sy) / den;
   }

public:
                     CCorrelationEngine() : m_window(60), m_tf(PERIOD_M5) {}

   void              SetWindow(const int w) { m_window = MathMax(20, w); }
   void              SetTimeframe(const ENUM_TIMEFRAMES tf) { m_tf = tf; }

   double            RollingCorrelation(const string symbol_a, const string symbol_b)
   {
      double a[], b[];
      ArraySetAsSeries(a, true);
      ArraySetAsSeries(b, true);

      int need = m_window + 1;
      int ca = CopyClose(symbol_a, m_tf, 0, need, a);
      int cb = CopyClose(symbol_b, m_tf, 0, need, b);
      int n  = MathMin(ca, cb) - 1;
      if(n < 3)
         return 0.0;

      double ra[], rb[];
      ArrayResize(ra, n);
      ArrayResize(rb, n);
      for(int i = 0; i < n; i++)
      {
         if(a[i + 1] <= 0.0 || b[i + 1] <= 0.0)
            return 0.0;
         ra[i] = (a[i] - a[i + 1]) / a[i + 1];
         rb[i] = (b[i] - b[i + 1]) / b[i + 1];
      }
      return Pearson(ra, rb, n);
   }
};

#endif // IBOVFLOW_CORRELATION_ENGINE_MQH
