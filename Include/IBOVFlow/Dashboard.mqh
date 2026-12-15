//+------------------------------------------------------------------+
//| Dashboard.mqh - painel grafico (modo live)                       |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_DASHBOARD_MQH
#define IBOVFLOW_DASHBOARD_MQH

#include <IBOVFlow\Types.mqh>

#define DASH_MAX_LINES        60
#define DASH_CONTRIB_SLOTS    5
#define DASH_DRAGGER_SLOTS    3
#define DASH_SECTOR_SLOTS     6
#define DASH_ALERT_SLOTS      4

class CDashboard
{
private:
   string            m_prefix;
   int               m_x;
   int               m_y;
   int               m_width;
   int               m_line_height;
   color             m_bg;
   color             m_border;
   color             m_text;
   int               m_redraw_interval_sec;
   datetime          m_last_redraw;
   bool              m_initialized;
   int               m_lines_used;

   string            ObjName(const string suffix) const
   {
      return m_prefix + suffix;
   }

   void              DeleteAll()
   {
      int total = ObjectsTotal(0, 0, -1);
      for(int i = total - 1; i >= 0; i--)
      {
         string name = ObjectName(0, i, 0, -1);
         if(StringFind(name, m_prefix) == 0)
            ObjectDelete(0, name);
      }
      m_initialized = false;
      m_lines_used = 0;
   }

   void              ResizeBackground(const int lines)
   {
      string name = ObjName("BG");
      int h = 24 + lines * m_line_height;
      if(h < 200) h = 200;
      ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   }

   void              CreateBg()
   {
      string name = ObjName("BG");
      if(ObjectFind(0, name) < 0)
         ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);

      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, m_x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, m_y);
      ObjectSetInteger(0, name, OBJPROP_XSIZE, m_width);
      ObjectSetInteger(0, name, OBJPROP_YSIZE, 480);
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR, m_bg);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, name, OBJPROP_COLOR, m_border);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   }

   void              SetLine(const int line, const string text, const color c = clrNONE, const int font_size = 9)
   {
      SetLineCol(line, 0, text, c, font_size);
   }

   void              SetLineCol(const int line, const int col, const string text, const color c = clrNONE, const int font_size = 9)
   {
      if(line < 0 || line >= DASH_MAX_LINES)
         return;

      string name = ObjName("L" + IntegerToString(line) + (col > 0 ? "_C" + IntegerToString(col) : ""));
      if(ObjectFind(0, name) < 0)
         ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);

      int x_offset = 12;
      if(col == 1) x_offset = 228;
      if(col == 2) x_offset = 442;

      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, m_x + x_offset);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, m_y + 10 + line * m_line_height);
      ObjectSetString(0, name, OBJPROP_TEXT, text);
      ObjectSetString(0, name, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, font_size);
      ObjectSetInteger(0, name, OBJPROP_COLOR, (c == clrNONE) ? m_text : c);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);

      if(line >= m_lines_used)
         m_lines_used = line + 1;
   }

   void              Section(int &line, const string title)
   {
      SetLine(line, title, clrSilver, 9);
      line++;
   }

   void              ClearLine(const int line)
   {
      string name0 = ObjName("L" + IntegerToString(line));
      string name1 = ObjName("L" + IntegerToString(line) + "_C1");
      string name2 = ObjName("L" + IntegerToString(line) + "_C2");
      if(ObjectFind(0, name0) >= 0) ObjectSetString(0, name0, OBJPROP_TEXT, "");
      if(ObjectFind(0, name1) >= 0) ObjectSetString(0, name1, OBJPROP_TEXT, "");
      if(ObjectFind(0, name2) >= 0) ObjectSetString(0, name2, OBJPROP_TEXT, "");
   }

   void              ClearTrailingLines(const int from_line)
   {
      for(int i = from_line; i < m_lines_used; i++)
         ClearLine(i);
      m_lines_used = from_line;
   }


   string DomText(const int s)
   {
      if(s==2)  return "DOMINANTE +";
      if(s==-2) return "DOMINANTE -";
      if(s==1)  return "NEUTRO +";
      if(s==-1) return "NEUTRO -";
      return "---";
   }
   color DomColor(const int s)
   {
      if(s==2)  return clrLime;
      if(s==-2) return clrOrangeRed;
      return clrYellow;
   }
   string TimerText(const int sec)
   {
      int s=MathMax(0,sec);
      if(s>=3600) return StringFormat("%02d:%02d:%02d",s/3600,(s%3600)/60,s%60);
      return StringFormat("%02d:%02d",s/60,s%60);
   }

   color             ZScoreColor(const double z)
   {
      if(z >= 2.0)  return clrOrangeRed;
      if(z <= -2.0) return clrDeepSkyBlue;
      return m_text;
   }


   //--- v1.20: quebra texto longo em linhas de ate max_chars, cortando em " | "
   void SetWrapped(int &line, string text, const color c, const int max_chars = 58)
   {
      while(StringLen(text) > max_chars)
      {
         int cut = -1;
         for(int p = StringFind(text, " | ", 0); p >= 0 && p <= max_chars; p = StringFind(text, " | ", p + 1))
            cut = p;
         if(cut <= 0)
         {
            SetLine(line++, StringSubstr(text, 0, max_chars), c, 9);
            text = StringSubstr(text, max_chars);
         }
         else
         {
            SetLine(line++, StringSubstr(text, 0, cut), c, 9);
            text = "   " + StringSubstr(text, cut + 3);
         }
      }
      if(StringLen(text) > 0)
         SetLine(line++, text, c, 9);
   }

   //--- v1.20: nome de setor cabe na coluna (max 18 chars); pontos sempre visiveis
   string SectorAbbrev(string name)
   {
      if(name == "Mineracao e Siderurgia")       return "Mineracao/Siderurg";
      if(name == "Holdings e Participacoes")     return "Holdings/Particip.";
      if(name == "Proteina Animal e Agronegocio") return "Proteina/Agroneg.";
      if(name == "Papel e Celulose")             return "Papel/Celulose";
      StringReplace(name, " e ", "/");
      if(StringLen(name) > 18)
         name = StringSubstr(name, 0, 18);
      return name;
   }

   string DomSign(const int s)
   {
      if(s == 2)  return "++";
      if(s == 1)  return "+";
      if(s == -1) return "-";
      if(s == -2) return "--";
      return "?";
   }

public:
                     CDashboard()
   {
      m_prefix               = "IBOVFLOW_";
      m_x                    = 2;
      m_y                    = 2;
      m_width = 700;
      m_line_height          = 16;
      m_bg                   = (color)C'18,20,26';
      m_border               = (color)C'55,60,72';
      m_text                 = clrGainsboro;
      m_redraw_interval_sec  = 1;
      m_last_redraw          = 0;
      m_initialized          = false;
      m_lines_used           = 0;
   }

   void              SetRedrawInterval(const int seconds)
   {
      m_redraw_interval_sec = MathMax(1, seconds);
   }

   void              Init()
   {
      if(m_initialized)
         return;
      DeleteAll();
      CreateBg();
      m_initialized = true;
   }

   void              Destroy() { DeleteAll(); }

   static void       PurgeAll(const long chart_id = 0)
   {
      const string prefix = "IBOVFLOW_";
      int total = ObjectsTotal(chart_id, 0, -1);
      for(int i = total - 1; i >= 0; i--)
      {
         string name = ObjectName(chart_id, i, 0, -1);
         if(StringFind(name, prefix) == 0)
            ObjectDelete(chart_id, name);
      }
   }

   void              Render(const FlowSnapshot &snap, const bool force_redraw = false)
   {
      if(!m_initialized)
         Init();

      int line = 0;

      SetLine(line++, StringFormat("IBOV INTERNAL FLOW   %s",
              TimeToString(snap.time, TIME_DATE|TIME_MINUTES)), clrGold, 9);

      if(snap.verdict_text != "")
      {
         Section(line, "REGIME & VEREDITO");
         SetLine(line++, snap.regime_text, snap.regime_title_color, 9);
         SetLine(line++, snap.decision_text, clrWhite, 9);
         for(int i = 0; i < snap.regime_lines; i++)
         {
            SetLineCol(line, 0, snap.regime_col1[i], snap.regime_cor1[i], 9);
            SetLineCol(line, 1, snap.regime_col2[i], snap.regime_cor2[i], 9);
            line++;
         }
         if(snap.dom_matrix_ready)
         {
            color wc = (snap.dom_weighted > 0.4) ? clrLime :
                       (snap.dom_weighted < -0.4) ? clrOrangeRed : clrYellow;
            SetLine(line++, StringFormat("Dom MTF D1/H1/M15/M5/M2: %s %s %s %s %s | pond %+.0f%%",
                    DomSign(snap.dom_curr[0]), DomSign(snap.dom_curr[1]),
                    DomSign(snap.dom_curr[2]), DomSign(snap.dom_curr[3]),
                    DomSign(snap.dom_curr[4]), snap.dom_weighted * 100.0), wc, 9);
         }
         SetWrapped(line, snap.verdict_text, clrGold, 58);
      }

      Section(line, "PRECO JUSTO & FLUXO");
      SetLineCol(line, 0, StringFormat("WIN Premium: %+.0f pts", snap.win_premium_pts),
                 (snap.win_premium_pts >= 0) ? clrLime : clrOrangeRed, 9);
      if(snap.cash_carry.fair_future > 0.0)
         SetLineCol(line, 1, StringFormat("Futuro justo: %.0f", snap.cash_carry.fair_future), clrWheat, 9);
      else if(snap.win_days_to_expiry > 0)
         SetLineCol(line, 1, StringFormat("Carry %+.0f | DU %d",
                    snap.win_carry_theory_pts, snap.win_days_to_expiry), clrWheat, 9);
      else
         SetLineCol(line, 1, " ", clrWheat, 9);
      line++;

      if(snap.cash_carry.fair_future > 0.0)
      {
         SetLineCol(line, 0, StringFormat("Diferenca LAST: %+.0f pts", snap.cash_carry.diff_last),
                    (snap.cash_carry.diff_last >= 0) ? clrOrange : clrDeepSkyBlue, 9);
         SetLineCol(line, 1, StringFormat("Dif - aluguel (D12): %+.0f pts", snap.cash_carry.diff_plus_rental),
                    (snap.cash_carry.diff_plus_rental >= 0) ? clrLime : clrSalmon, 9);
         line++;
         SetLine(line++, StringFormat("Juros %+.0f | Aluguel %+.0f | DU %.0f | tx %.2f%%",
                 snap.cash_carry.juros_pts, snap.cash_carry.rental_pts,
                 snap.cash_carry.du, snap.cash_carry.rate_annual * 100.0), clrGainsboro, 9);
         if(snap.cash_carry.auction_window)
            SetLine(line++, "Leilao: PreTeo = open M1/D1 (proxy)", clrYellow, 9);
      }

      SetLineCol(line, 0, StringFormat("Spread z: %+.2f | mean %+.0f",
                 snap.spread.z_score, snap.spread.rolling_mean), ZScoreColor(snap.spread.z_score), 9);
      SetLineCol(line, 1, StringFormat("Corr WIN-IBOV: %.2f", snap.corr_win_ibov), clrLightSteelBlue, 9);
      line++;
      SetLine(line++, StringFormat("IBOV real/synth: %+.2f%% / %+.2f%% | div %+.2f%%",
              snap.ibov_real, snap.ibov_synthetic_pct, snap.ibov_divergence_pct), clrGainsboro, 9);

      SetLineCol(line, 0, "TOP CONTRIBUTORS", clrSilver, 9);
      SetLineCol(line, 1, "TOP DRAGGERS", clrSilver, 9);
      SetLineCol(line, 2, "SECTOR PRESSURE", clrSilver, 9);
      line++;
      for(int i = 0; i < 6; i++)
      {
         if(i < snap.contributor_count)
            SetLineCol(line, 0, StringFormat("  %s  %+.0f pts", snap.top_contributors[i].symbol,
                       snap.top_contributors[i].points),
                       (snap.top_contributors[i].points >= 0) ? clrLime : clrOrangeRed, 9);
         else SetLineCol(line, 0, " ", clrGainsboro, 9);
         if(i < snap.dragger_count)
            SetLineCol(line, 1, StringFormat("  %s  %+.0f pts", snap.top_draggers[i].symbol,
                       snap.top_draggers[i].points), clrOrangeRed, 9);
         else SetLineCol(line, 1, " ", clrGainsboro, 9);
         if(i < snap.sector_count)
            SetLineCol(line, 2, StringFormat(" %-18s %+4.0f", SectorAbbrev(snap.sectors[i].sector),
                       snap.sectors[i].points),
                       (snap.sectors[i].points >= 0) ? clrPaleGreen : clrSalmon, 9);
         else SetLineCol(line, 2, " ", clrGainsboro, 9);
         line++;
      }

      SetLineCol(line, 0, StringFormat("BREADTH  %d up | %d down | AD %+d",
                 snap.breadth.advancing, snap.breadth.declining,
                 snap.breadth.advance_decline), clrWhite, 9);
      if(snap.breadth.pct_above_vwap > 0.0 || snap.breadth.pct_above_ma > 0.0)
         SetLineCol(line, 1, StringFormat("acima VWAP %.0f%% | MA %.0f%%",
                    snap.breadth.pct_above_vwap, snap.breadth.pct_above_ma), clrDarkGray, 9);
      else
         SetLineCol(line, 1, " ", clrDarkGray, 9);
      line++;

      if(snap.macro_text!="") SetLine(line++, snap.macro_text, clrLightSteelBlue, 9);
      Section(line, "ALERTS");
      int shown = MathMin(snap.alert_count, DASH_ALERT_SLOTS);
      if(shown == 0)
         SetLine(line++, "  sem alertas", clrDarkGray, 9);
      for(int a = 0; a < shown; a++)
      {
         color ac = (snap.alerts[a].severity >= 3) ? clrRed : clrOrange;
         SetWrapped(line, "  * " + snap.alerts[a].message, ac, 58);
      }
      if(snap.alert_count > shown)
         SetLine(line++, StringFormat("  + %d outros alertas", snap.alert_count - shown), clrOrange, 9);

      ClearTrailingLines(line);
      ResizeBackground(line);

      datetime now = TimeCurrent();
      if(force_redraw || m_last_redraw == 0 ||
         (now - m_last_redraw) >= m_redraw_interval_sec)
      {
         ChartRedraw(0);
         m_last_redraw = now;
      }
   }
};

#endif // IBOVFLOW_DASHBOARD_MQH
