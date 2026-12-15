//+------------------------------------------------------------------+
//| SectorEngine.mqh                                                 |
//+------------------------------------------------------------------+
#ifndef IBOVFLOW_SECTOR_ENGINE_MQH
#define IBOVFLOW_SECTOR_ENGINE_MQH

#include <IBOVFlow\ContributionEngine.mqh>

class CSectorEngine
{
private:
   SectorPressure    m_sectors[];
   int               m_count;

   int               FindSector(const string name)
   {
      for(int i = 0; i < m_count; i++)
         if(m_sectors[i].sector == name)
            return i;
      return -1;
   }

public:
                     CSectorEngine() : m_count(0) {}

   bool              Compute(CContributionEngine &contrib)
   {
      m_count = 0;
      ArrayResize(m_sectors, 0);

      int n = contrib.Count();
      for(int i = 0; i < n; i++)
      {
         ContributionRow row;
         contrib.Get(i, row);
         string sec = (row.sector == "") ? "outros" : row.sector;

         int idx = FindSector(sec);
         if(idx < 0)
         {
            idx = m_count++;
            ArrayResize(m_sectors, m_count);
            m_sectors[idx].sector = sec;
            m_sectors[idx].points = 0.0;
            m_sectors[idx].count  = 0;
         }
         m_sectors[idx].points += row.points;
         m_sectors[idx].count++;
      }

      for(int i = 0; i < m_count - 1; i++)
         for(int j = i + 1; j < m_count; j++)
            if(m_sectors[j].points > m_sectors[i].points)
            {
               SectorPressure t = m_sectors[i];
               m_sectors[i] = m_sectors[j];
               m_sectors[j] = t;
            }
      return true;
   }

   int               Count() const { return m_count; }

   bool              Get(const int index, SectorPressure &out) const
   {
      if(index < 0 || index >= m_count)
         return false;
      out = m_sectors[index];
      return true;
   }
};

#endif // IBOVFLOW_SECTOR_ENGINE_MQH
