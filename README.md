# IBOVFlow — Monitor de Direcionamento WINFUT

Monitor de direcionamento para o mini índice (WIN/WINFUT) no MetaTrader 5. Ele funde o fluxo interno do Ibovespa (contribuidores, breadth, setores, preço justo cash-and-carry) com o regime de mercado (tendência, VWAP, OBV, dominante multi-timeframe) e entrega uma linha de **DECISAO** legível: priorizar compras, priorizar vendas, não perseguir, range ou **CONFLITO** quando regime e fluxo discordam.

> É um monitor de direcionamento, **não um setup de entrada**. Ele responde "para que lado o mercado está inclinado e com que qualidade", não "compre agora".

## O que o painel mostra

- **REGIME & VEREDITO** — regime (UP/DOWN/RANGE/EXHAUST) com score 0–100, estrutura, viés do dia, alinhamento dominante MTF, JumpL (Lee–Mykland), eficiência de Kaufman, fase da sessão e distância do ajuste.
- **DECISAO** — leitura final, com guarda de conflito: se o regime diz UP mas breadth < 35%, alinhamento MTF < -0,20 ou viés vendedor com preço abaixo da VWAP, a decisão vira CONFLITO em vez de recomendar contra o fluxo.
- **PREÇO JUSTO & FLUXO** — futuro justo por cash-and-carry (IBOV capitalizado ao DI menos aluguel), diferença em pontos e z-score do resíduo.
- **Contribuidores / Draggers / Pressão setorial** — quem empurra o índice, lado a lado.
- **Breadth** — ações em alta/baixa e AD.
- **EXTERNO** — variação do dia de WDO$ e WSP$ (configurável), para separar vento externo de fluxo interno.
- **Alertas** — mudanças de regime e desvios relevantes.

Cores semânticas em todo o painel: verde comprador, vermelho vendedor, amarelo neutro, laranja exaustão, magenta jump extremo. Fonte uniforme (9), painel largo de propósito: nada cortado.

## Instalação

Os arquivos precisam ser copiados para a pasta de dados do MetaTrader 5:

1. No MT5, abra **Arquivo → Abrir Pasta de Dados**.
2. Copie `IBOVFlowEngine.mq5` para `MQL5/Indicators/` (ou `MQL5/Experts/`, conforme sua organização).
3. Copie a pasta `Include/IBOVFlow/` inteira para `MQL5/Include/`, de forma que os módulos fiquem em `MQL5/Include/IBOVFlow/*.mqh`. São 17 módulos: Types, DataCollector, IbovWeights, ContributionEngine, SyntheticIbov, SpreadEngine, SectorEngine, BreadthEngine, MacroEngine, AlertEngine, CorrelationEngine, SnapshotLogger, DatabaseLogger, Dashboard, CashCarry, VerdictEngine e RegimeEngine.
4. Abra `IBOVFlowEngine.mq5` no MetaEditor e compile (F7). Sem os includes no lugar, a compilação falha com erro de arquivo não encontrado.
5. Arraste o indicador para um gráfico do WIN$ (M5 ou M15 funcionam bem) e confira os inputs: símbolo do WIN, símbolo do IBOV, símbolos externos (`WDO$,WSP$` por padrão — ajuste aos nomes da sua corretora) e intervalo de atualização.

Pré-requisitos: os símbolos das ações do Ibovespa precisam estar no Market Watch para o cálculo de contribuidores/breadth; sem eles, o fluxo interno fica incompleto.

## Como ler

Regra prática: **decisão primeiro, confirmação no breadth e no viés do dia, risco na distância da VWAP**. Score de regime 50–70 é tendência presente; acima de 80, alinhamento forte; abaixo de 40, desconfie. Distância além de ±2 ATR da VWAP é exaustão provável, não entrada. Se decisão, breadth e viés não concordam, o painel mostra CONFLITO — e a resposta é aguardar.

## Versão

v1.26 — compilada e validada em pregão real (dez/2026), com linha EXTERNO e guarda de conflito por breadth/alinhamento. Limiares atuais: breadth 35/65, alinhamento MTF ±0,20. Calibre um limiar por vez, com vários pregões comparáveis — um dia só não calibra nada.

## Aviso

Ferramenta educacional e de estudo de mercado. Não é recomendação de investimento. Day trade envolve risco de perda do capital.
