# GymPix — interface de gestão

A referência visual é o painel do NextOS. A identidade, os dados e os fluxos são do GymPix.

## Superfícies e tipografia

- No tema claro, use fundo branco, lateral `#FAFAFA`, linhas `#D4D4D8`, texto e ações principais em grafite `#1F242D` e texto auxiliar `#52525B`.
- Reserve o dourado para a marca e o foco dos controles. Use `#85670E` sobre branco e `#C9A227` sobre grafite. Cores de status acompanham rótulos legíveis.
- Use a fonte local Geist. Títulos de página em 20 px seminegrito, seções em 16 px, corpo em 14 px e rótulos em 12–13 px. Números tabulares nos indicadores e valores em reais com formatação brasileira.
- Mantenha os cantos retos em botões, campos, menus, painéis e diálogos. Use divisórias de 1 a 1,5 px e evite gradientes, sombras decorativas e animações de entrada nas listas.
- Para o tema escuro, respeite as cores de superfície e texto de `Theme.of(context).colorScheme` e as cores semânticas de `AppThemeExtensions`. O fundo do QR Pix permanece branco.

## Organização das telas

- A partir de 900 px, use lateral fixa de 224 px com marca, exportação, navegação e sessão. Centralize o conteúdo com largura útil máxima de 1152 px.
- Em telas menores, use cabeçalho grafite, barra inferior fixa e três destinos de largura igual. Mantenha as ações acessíveis por toque e permita quebra de linha em telas estreitas.
- Separe os indicadores de alunos e os valores financeiros em duas faixas. No celular, alinhe os valores à direita se faltar espaço para três colunas. Use linhas com divisórias para vencimentos e atalhos.
- Em Alunos, mantenha o cadastro no cabeçalho, a busca junto da ordenação e os filtros em abas roláveis com sublinhado ativo. Use colunas alinhadas no desktop e distribua os botões em duas colunas no celular.
- Em Ajustes, agrupe as opções por seção com título, descrição e divisor. Em formulários, preserve as mensagens de validação e os estados de foco, erro e carregamento.

As alterações de apresentação devem preservar rotas, filtros, contratos de dados, permissões e integrações de cobrança.
