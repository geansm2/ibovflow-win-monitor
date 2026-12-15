//+------------------------------------------------------------------+
//| CashCarry.mqh - logica cash_dde.xlsm (planilha sem RTD)          |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_CASH_CARRY_MQH
#define IBOVFLOW_CASH_CARRY_MQH

#include <IBOVFlow\Types.mqh>

class CCashCarry
{
private:
   double            m_rental_annual;
   double            m_flat_rate;
   string            m_di_symbol;

   bool              IsWeekend(datetime t)
   {
      MqlDateTime dt;
      TimeToStruct(t, dt);
      return (dt.day_of_week == 0 || dt.day_of_week == 6);
   }

   int               BusinessDaysBetween(datetime from_t, datetime to_t)
   {
      if(to_t <= from_t)
         return 0;
      int days = 0;
      datetime t = from_t;
      while(t < to_t)
      {
         if(!IsWeekend(t))
            days++;
         t += 86400;
      }
      return days;
   }



   double            RateForDU(const int du)
   {
      if(m_di_symbol == "" || !SymbolInfoInteger(m_di_symbol, SYMBOL_SELECT))
         return m_flat_rate;

      double rate = SymbolInfoDouble(m_di_symbol, SYMBOL_LAST);
      if(rate > 0.0)
         return rate / 100.0;

      return m_flat_rate;
   }

   double            CompoundPoints(const double base, const double rate, const int du) const
   {
      if(base <= 0.0 || du <= 0)
         return 0.0;
      return base * (MathPow(1.0 + rate, (double)du / 252.0) - 1.0);
   }

   double            FairFuture(const double ibov_cash, const double rate, const int du) const
   {
      if(ibov_cash <= 0.0 || du <= 0)
         return ibov_cash;
      return ibov_cash * MathPow(1.0 + rate, (double)du / 252.0);
   }

public:
                     CCashCarry() : m_rental_annual(0.006), m_flat_rate(0.1175),
                     m_di_symbol("")
   {
   }

   void              SetFlatRatePct(const double pct) { m_flat_rate = pct / 100.0; }
   void              SetRentalRatePct(const double pct) { m_rental_annual = pct / 100.0; }
   void              SetDISymbol(const string symbol)
   {
      m_di_symbol = symbol;
      if(m_di_symbol != "")
      {
         SymbolSelect(m_di_symbol, true);
         Print("IBOVFlow CashCarry: usando juros em tempo real do ativo ", m_di_symbol);
      }
   }

   bool              IsAuctionWindow() const
   {
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      return (dt.hour * 60 + dt.min < 10 * 60 + 20);
   }

   // Proxy PreTeo (planilha RTD PreTeo): open M1 do dia ou open D1
   double            TheoreticalOrLast(const string symbol)
   {
      if(!IsAuctionWindow())
         return SymbolInfoDouble(symbol, SYMBOL_LAST);

      MqlRates r[];
      if(CopyRates(symbol, PERIOD_M1, 0, 1, r) >= 1 && r[0].open > 0.0)
         return r[0].open;

      double o = iOpen(symbol, PERIOD_D1, 0);
      if(o > 0.0)
         return o;

      return SymbolInfoDouble(symbol, SYMBOL_LAST);
   }

   datetime          CalcWinExpiration(datetime t) const
   {
      MqlDateTime dt;
      TimeToStruct(t, dt);
      
      int m = dt.mon;
      int y = dt.year;
      
      if(m % 2 != 0)
      {
         m++;
         if(m > 12) { m = 2; y++; }
      }
      
      datetime exp = ClosestWednesdayTo15th(y, m);
      
      if(t >= exp)
      {
         m += 2;
         if(m > 12) { m = 2; y++; }
         exp = ClosestWednesdayTo15th(y, m);
      }
      return exp;
   }
   
   datetime          ClosestWednesdayTo15th(int year, int month) const
   {
      MqlDateTime dt;
      dt.year = year;
      dt.mon = month;
      dt.day = 15;
      dt.hour = 18; 
      dt.min = 0;
      dt.sec = 0;
      
      datetime t15 = StructToTime(dt);
      TimeToStruct(t15, dt); 
      
      int diff = 3 - dt.day_of_week; // 3 = Quarta-feira
      if(diff > 3) diff -= 7;
      if(diff < -3) diff += 7;
      
      return t15 + diff * 86400;
   }

   bool              Compute(const string win_symbol,
                             const double ibov_cash,
                             const double win_last,
                             CashCarryState &out)
   {
      ZeroMemory(out);
      out.auction_window = IsAuctionWindow();
      out.used_theoretical = out.auction_window;
      out.ibov_cash = ibov_cash;
      out.win_last = win_last;

      if(ibov_cash <= 0.0 || win_last <= 0.0)
         return false;

      datetime exp = (datetime)SymbolInfoInteger(win_symbol, SYMBOL_EXPIRATION_TIME);
      
      // No Strategy Tester, contratos contínuos (WIN$) retornam 0 de vencimento.
      // Calculamos dinamicamente a próxima quarta-feira mais próxima do dia 15 de um mês par.
      if(exp == 0 && StringFind(win_symbol, "WIN") >= 0)
         exp = CalcWinExpiration(TimeCurrent());

      int du = BusinessDaysBetween(TimeCurrent(), exp);
      if(du < 0) du = 0;
      out.du = du;

      out.rate_annual = RateForDU(du);
      out.rental_annual = m_rental_annual;

      out.juros_pts = CompoundPoints(ibov_cash, out.rate_annual, du);
      out.fair_future = FairFuture(ibov_cash, out.rate_annual, du);
      out.diff_last = win_last - out.fair_future;
      out.rental_pts = CompoundPoints(ibov_cash, out.rental_annual, du);
      out.diff_plus_rental = out.diff_last + out.rental_pts;

      return true;
   }
};

#endif // IBOVFLOW_CASH_CARRY_MQH
