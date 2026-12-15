# IBOVFlow — Monitor de Direcionamento WINFUT

Monitor de direcionamento para o mini índice (WIN/WINFUT) no MetaTrader 5. Ele funde o fluxo interno do Ibovespa (contribuidores, breadth, setores, preço justo cash-and-carry) com o regime de mercado (tendência, VWAP, OBV, dominante multi-timeframe) e entrega uma linha de **DECISAO** legível: priorizar compras, priorizar vendas, não perseguir, range ou **CONFLITO** quando regime e fluxo discordam.

> É um monitor de direcionamento, **não um setup de entrada**. Ele responde "para que lado o mercado está inclinado e com que qualidade", não "compre agora".
<img width="705" height="556" alt="image" src="https://github.com/user-attachments/assets/5486ac93-a5cc-4bbb-82bf-4a88f79c85ee" />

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

## Pesos das ações e calibração (ibov_weights.csv)

O arquivo `ibov_weights.csv` traz o peso percentual de cada ação na carteira teórica do Ibovespa (ex.: `VALE3,11.5` significa 11,5% do índice). Esses pesos são definidos e recalculados pela B3 a cada quadrimestre (rebalanceamento da carteira teórica) e divulgados no site da B3; entre rebalanceamentos, o peso efetivo de cada papel flutua com o preço. Por isso o CSV precisa ser atualizado quando a B3 divulga a nova composição — peso desatualizado distorce contribuidores, breadth ponderado e o IBOV sintético. São 76 papéis no arquivo atual.

Na instalação, copie `ibov_weights.csv` para a pasta `MQL5/Files/` (é de lá que o indicador lê, conforme o input `InpWeightsFile`). Se o arquivo não existir, o indicador usa pesos embutidos de fallback (`InpFallbackEmbedded`), que servem para rodar, mas envelhecem.

## Como a contribuição em pontos é calculada (e o efeito do gap de abertura)

A contribuição de cada ação é aproximada por:

`pontos ≈ (peso% / 100) × variação% da ação × (nível do índice / 100)`

O ponto importante: a variação da ação é medida **a partir da abertura do dia**, não do fechamento anterior. Isso reproduz como o índice "nasce" no pregão:

- Se a ação **abre em gap de alta** e depois cai até fechar o dia com variação zero em relação à abertura, o range do dia é zero — mas ela **adicionou pontos na abertura** do IBOV e foi devolvendo esses pontos ao longo do dia. No painel, ela aparece como dragger durante a queda, mesmo "fechando no zero a zero" do dia.
- O inverso vale para **gap de baixa**: a ação retira pontos do índice já na abertura; se depois se recupera até a abertura, ela devolve os pontos e aparece como contribuidora na recuperação.

Em outras palavras: o painel mede **fluxo intradiário a partir da abertura**, que é o que importa para quem opera o WIN no dia. Um papel pode estar positivo no dia (vs fechamento anterior) e ainda assim estar degradando pontos desde a abertura — e é essa degradação que o monitor mostra, porque é ela que pressiona o futuro durante o pregão.

## Licença — código aberto (MIT)

Este projeto é **código aberto**, licenciado sob a licença **MIT**: você pode usar, copiar, modificar, mesclar, publicar, distribuir e até vender cópias, desde que mantenha o aviso de copyright e o texto da licença. O software é fornecido "como está", sem garantia de qualquer tipo.

A escolha é deliberada. Ferramenta de leitura de mercado e gestão de risco rende mais aberta do que fechada: quem opera day trade ganha ao enxergar o fluxo com clareza, gerenciar o risco com disciplina e adaptar o monitor à própria leitura — e o código melhora quando outras pessoas testam, questionam os limiares e propõem ajustes. Se você melhorar algo, considere compartilhar de volta.

Isso não muda o aviso acima: código livre não é recomendação de investimento, e o risco de operar continua sendo de quem opera.
