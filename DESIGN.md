# DESIGN.md — Sistema de Gerenciamento de Academias (Referência Tecnofit)

## 1. Identidade Visual & Estética
- **Tom visual geral:** SaaS operacional moderno, limpo e de alta legibilidade, com densidade de informação equilibrada. O produto combina superfícies claras (`#FFFFFF` / `#F8F9FC`) para leitura rápida de tabelas, gráficos e KPIs com acentos vibrantes de marca (roxo/índigo em componentes internos e amarelo/grafite na captura promocional/modal da Tecnofit).
- **Diretrizes de contraste e hierarquia visual:**
  - Priorizar alto contraste em textos principais e valores financeiros (`>= 4.5:1` em texto escuro sobre superfícies claras, e texto escuro sobre o amarelo de destaque em CTAs/modals).
  - Separar áreas de conteúdo por superfícies brancas com bordas finas ou elevação suave, evitando excesso de sombras pesadas.
  - Usar cores semânticas apenas para estados críticos (receita, pendência, inadimplência, NPS) para não competir com o foco do usuário.

## 2. Paleta de Cores (Design Tokens)
| Token | HEX | Uso recomendado |
| :--- | :--- | :--- |
| `--color-primary` | `#6C5CE7` | Ações internas principais, barras de meta, abas ativas e ícones de destaque em dashboards |
| `--color-secondary` | `#1F2421` | Tipografia de alto contraste, cabeçalhos, botões escuros (ex.: "CONTINUAR") e fundos de apresentação |
| `--color-accent-cta` | `#F5E642` | Destaque promocional/conversão, botões de envio em fluxos de engajamento e barras de alerta financeiro |
| `--color-bg-main` | `#222522` | Fundo externo de vitrine/apresentação (em aplicações web internas, usar `#F4F5F8` como canvas neutro) |
| `--color-surface-card` | `#FFFFFF` | Cards de KPI, tabelas, modais de dados, gráficos e painéis operacionais |
| `--color-border-subtle` | `#E2E5EA` | Divisores de linha, bordas de inputs, separadores de tabela e contornos de cards |
| `--color-text-primary` | `#1E2229` | Títulos, nomes de alunos, valores monetários e status em destaque |
| `--color-text-secondary` | `#6B7280` | Subtítulos, labels, datas, descrições auxiliares e placeholders |
| `--color-semantic-success` | `#00A86B` | Mensalidades pagas, saldo positivo, check-in concluído e faixas altas de NPS |
| `--color-semantic-warning` | `#F59E0B` | Cobranças pendentes, parcelas a vencer, faixas intermediárias de gráficos/NPS |
| `--color-semantic-error` | `#D9264E` | Inadimplência, alertas críticos, faixas negativas de NPS e ações destrutivas |
| `--color-semantic-info` | `#5B6BF0` | Links de ação, filtros ativos, indicadores de tendência e informações de apoio |

## 3. Tipografia
- **Família tipográfica principal:** `Inter` ou `Plus Jakarta Sans` (equivalentes gratuitas do Google Fonts mais próximas para UI sans-serif geométrica/humanista com ótimo suporte a números tabulares).
- **Escala tipográfica:**
  - **H1 (Títulos de página / destaque):** `24px–28px` (`1.5rem–1.75rem`), `font-weight: 700`, `line-height: 1.2`.
  - **H2 (Títulos de seção / cards):** `18px–20px` (`1.125rem–1.25rem`), `font-weight: 700`, `line-height: 1.3`.
  - **H3 (Subtítulos / cabeçalhos de bloco):** `14px–16px` (`0.875rem–1rem`), `font-weight: 600`, `line-height: 1.4`.
  - **Corpo (Texto padrão / células):** `13px–14px` (`0.8125rem–0.875rem`), `font-weight: 400` a `500`, `line-height: 1.45`.
  - **Labels / Meta (datas, filtros, captions):** `11px–12px` (`0.6875rem–0.75rem`), `font-weight: 500` a `600`, `line-height: 1.35`.
  - **KPIs numéricos (valores monetários e métricas):** `22px–32px` (`1.375rem–2rem`), `font-weight: 700`, `line-height: 1.15`, com `font-variant-numeric: tabular-nums`.

## 4. Espaçamento, Layout e Grid
- **Sistema de espaçamento base:** Escala de `4px` (`space-1 = 4px`, `space-2 = 8px`, `space-3 = 12px`, `space-4 = 16px`, `space-6 = 24px`, `space-8 = 32px`).
- **Estrutura padrão de dashboard:**
  - **Sidebar:** Fixa no desktop (`220px–260px`), colapsável no tablet/mobile em drawer ou barra inferior de ícones em fluxos mobile.
  - **Header:** Barra superior compacta (`56px–64px`) com título/contexto, ações rápidas à direita e filtros contextuais logo abaixo.
  - **Área de conteúdo:** Grid fluido de 12 colunas com gap de `16px–24px`, largura máxima recomendada de `1280px–1440px` em telas grandes.
  - **Responsividade:** Colapsar grids de KPI/gráficos para 2 colunas em tablet e 1 coluna em mobile; manter tabelas com rolagem horizontal controlada.
- **Raios de borda (`border-radius`):**
  - Cards e modais: `12px–16px`.
  - Botões e inputs: `6px–10px`.
  - Badges e barras de progresso: `4px` (retangular suave) ou `9999px` (pill).
- **Sombras e bordas sutis:**
  - Preferir bordas de `1px solid #E2E5EA` em listas e blocos financeiros.
  - Usar elevação suave (`0 8px 24px rgba(15, 23, 42, 0.12)`) apenas em popovers, tooltips de gráficos e modais sobrepostos.

## 5. Padrões de Componentes
- **Botões:**
  - **Primário:** Preenchimento sólido em roxo (`#6C5CE7`) ou destaque de conversão (`#F5E642` com texto `#1F2421`); *hover* com escurecimento de ~8–12%; *disabled* com opacidade `0.45` e sem clique.
  - **Secundário / Outline:** Fundo branco/transparente com borda `1px solid #6C5CE7` ou `#CBD5E1` e texto em destaque; *hover* com fundo `#F4F3FF`.
  - **Ghost:** Sem borda e sem fundo no estado normal; *hover* com superfície `#F1F3F6`.
  - **Destrutivo:** Borda ou preenchimento em `#D9264E`; *hover* com tom mais fechado e confirmação em modal.
- **Cards de KPI:**
  - Estrutura em 3 camadas: (1) label superior em uppercase/semi-bold (`11px–12px`), (2) valor principal em destaque tabular à direita ou abaixo de ícone/badge em superfície neutra, (3) micro-legenda ou barra de progresso de meta.
- **Tabelas e Listas:**
  - Cabeçalho em caixa alta discreta (`11px–12px`, `font-weight: 600`, cor secundária).
  - Padding de células de `10px–14px` vertical e `12px–16px` horizontal.
  - Alinhamento: textos e avatares à esquerda, datas/status centralizados ou à esquerda, valores monetários/percentuais à direita.
  - Interação: linha alternada sutil ou *hover* em `#F8F9FC`, com avatar circular de `28px–36px` quando houver aluno/consultor.
  - Badges de status: texto forte (ex.: `Pendente`, `Pago`, `Atrasado`) com fundo translúcido correspondente.
- **Inputs e Formulários:**
  - Altura de `38px–44px`, borda `1px solid #CBD5E1` (ou `#1F2421` em modais de alto contraste), label claro acima do campo.
  - Foco: anel/borda de `1.5px–2px` na cor primária sem deslocar o layout.
  - Erro: borda `#D9264E` + mensagem curta de validação logo abaixo do input.
- **Navegação:**
  - Itens inativos em cinza neutro com ícone de linha simples.
  - Item ativo com destaque de cor primária (`#6C5CE7`), fundo suave ou indicador lateral/pill de alto reconhecimento.

## 6. Regras de Aplicação para o Agente de IA
- **FAÇA:**
  - Preservar toda a lógica de negócio, rotas, filtros e integrações (incluindo fluxos de cobrança/Pix e gestão de alunos) ao refatorar telas.
  - Mapear cores e espaçamentos para variáveis/tokens antes de alterar componentes individuais.
  - Manter números financeiros e de KPIs com alinhamento tabular e formatação `pt-BR` (`R$`, datas `DD/MM/AAAA`).
  - Garantir legibilidade em modais e formulários respeitando contraste mínimo de texto.
- **NÃO FAÇA:**
  - Não misturar mais de duas cores de marca fortes na mesma tela (evitar excesso de amarelo + roxo + vermelho sem função semântica).
  - Não aplicar sombras pesadas em todas as linhas de tabela ou cards empilhados.
  - Não alterar nomes de campos, contratos de API ou regras de permissão durante a refatoração visual.
  - Não substituir tabelas operacionais densas por cards gigantes que exijam rolagem excessiva no desktop.
