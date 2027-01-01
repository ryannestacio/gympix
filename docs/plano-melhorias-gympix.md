# GymPix — plano de melhorias e validação

**Publicação aprovada com o portal em manutenção** · Base local `cb0cfcf` · 01/01/2027

O diagnóstico original e as referências de linhas abaixo correspondem à base anterior. Três revisões estáticas cobriram segurança, desempenho e experiência de uso. As conclusões descrevem o código local. Faltam confirmar as regras publicadas, medir custos e latência e testar as telas em dispositivos. Não há evidência nesta revisão de acesso indevido efetivo.

## 1. Segurança e privacidade

**1A · Crítica · Proteger a configuração financeira.** Em `firestore.rules:50–55,91,119–133`, algumas alterações de academia e Pix exigem apenas um vínculo existente. O teste em `emulator-tests/firestore.rules.test.mjs:305–338` aceita alterações mesmo com vínculo ou academia inativos.

- Decisão aprovada. somente o proprietário ativo de uma academia ativa altera o destinatário Pix. Administradores e equipe mantêm as operações de cobrança autorizadas. Separar cadastro inicial, edição de perfil e reativação. Restringir os campos permitidos em cada operação.
- Aceite: no emulador, testar proprietário, administrador, equipe, inativos, anônimos e outra academia. Confirmar que cadastro inicial e geração de QR continuam funcionando e que contas sem autorização não alteram o recebedor nem o próprio status.

**1B · Crítica · Autenticar antes de entregar dados do portal.** A leitura individual anônima permitida em `firestore.rules:110–115` inclui dados pessoais, financeiros e o hash da senha em `lib/features/alunos/repository/aluno_mapper.dart:75–96`. A verificação atual ocorre no cliente em `lib/features/portal_aluno/providers/portal_auth_provider.dart:160–168`.

**1C · Alta · Eliminar senhas legíveis e previsíveis.** O formulário reaproveita senha e permite matrícula como padrão. O mapeador grava senha e hash. Ver `lib/features/alunos/ui/aluno_form_sheet.dart:129–130,342–354` e `aluno_mapper.dart:44–48`.

1. Aprovar a arquitetura da autenticação, o custo de eventual serviço de backend e o canal de ativação individual. Preservar o acesso por academia e matrícula.
2. Implementar validação no servidor, limites de tentativas e sessão vinculada à academia e ao aluno. Entregar apenas os campos necessários à sessão, sem credenciais. Separar alteração cadastral de redefinição de senha.
3. Ajustar a sincronização descrita em 3A antes de migrar contas. Ensaiar com dados fictícios, validar a transição de usuários antigos e exigir redefinição das senhas padrão. Coordenar a atualização do cliente e das regras para bloquear leituras públicas. Remover dados legados em lotes verificáveis após autorização específica.
4. Aceite: substituir o teste de leitura pública em `emulator-tests/firestore.rules.test.mjs:83–115`. Validar acesso próprio, negação entre alunos e academias, inativação, recuperação e edição sem redefinição indevida. Uma segunda migração não deve recriar credenciais nem duplicar registros.

## 2. Consistência financeira e experiência de uso

**2A · Alta · Fazer o detalhamento reproduzir o indicador.** O painel usa o mês selecionado, enquanto a lista recalcula filtros com a data atual. “Em aberto total” encaminha para atrasados, embora inclua parcelas no prazo. O percentual de inadimplência considera qualquer saldo em aberto. Ver `lib/features/home/ui/home_page.dart:23–33,103–197,449–474`, `lib/features/alunos/providers/alunos_providers.dart:415–463` e `lib/features/alunos/ui/alunos_page.dart:136–185`.

- Decisão aprovada. separar “Atrasados no mês”, “Saldo em aberto até o mês” e “Alunos com dívida vencida hoje”. Calcular inadimplência por alunos ativos com parcela vencida até a data de referência, divididos pelos ativos considerados. Confirmar a base histórica para alunos inativados. Exibir centavos nos valores financeiros.
- Abrir detalhes com o mesmo período e critério do indicador. Informar a competência antes de confirmar pagamento. A consulta de um mês passado não deve mudar silenciosamente a competência de uma cobrança.
- Aceite: reproduzir sete alunos com parcelas anteriores vencidas e nenhuma parcela vencida no mês. O resumo mensal deve indicar zero atrasados e a fila atual deve listar sete. Testar parcela a vencer, pagamento retroativo, mudança de mês e valores com centavos. Conferir somas, contagens e relatórios.

**2B · Alta · Distinguir falha, carregamento e saldo zero.** A conversão de dados ausentes em lista vazia pode exibir valores zerados e ausência de pendências. Ver `alunos_providers.dart:401–404`, `home_page.dart:41–46` e `lib/features/alunos/ui/widgets/alunos_header_section.dart:322–326`. Exibir carregamento, última sincronização confirmada, indicação de dados antigos e nova tentativa. Testar falha inicial, perda de rede, recuperação e academia vazia. Exibir zero somente com dados válidos.

**2C · Média · Melhorar teclado e telas estreitas.** Em `home_page.dart:400–442` e `aluno_form_sheet.dart:265–335`, tornar o retorno ao mês atual acessível por teclado, garantir alvo de toque de 48 px e empilhar campos quando faltar espaço. Validar 320, 390 e 1260 px, temas claro e escuro e texto a 200%, sem cortes ou perda de ações.

## 3. Desempenho e Firestore

**3A · Alta · Evitar regravações do portal.** A chave de execução depende da quantidade de alunos e o lote regrava projeções inalteradas. Ver `alunos_providers.dart:128–153` e `lib/features/alunos/repository/alunos_repository.dart:824–855`. Retirar a migração da abertura do painel, versioná-la por academia e permitir retomada. Preservar gravações atômicas individuais. Aceite no emulador: reabrir sem mudanças gera zero gravação de projeções e cadastrar um aluno não regrava outros.

**3B · Alta · Unificar a lista.** Em `alunos_page.dart:59–70,142–145,219–250`, paginação e histórico integral coexistem. Em `alunos_providers.dart:170–205`, revisar o ciclo de vida da paginação. Usar uma fonte para a lista e descartar estado na troca de sessão. Testar 100 alunos, rolagem, busca, filtros e troca de academia sem dados residuais nem consulta paginada redundante.

**3C · Média · Reduzir recálculos.** Depois de aprovar 2A, derivar resumos por aluno e período, separando alertas de hoje do mês consultado. Ver `alunos_providers.dart:439–453`, `lib/features/alunos/models/aluno.dart:254–297` e `home_page.dart:449–474`. Comparar antes e depois com 1.000 alunos fictícios e 24 meses, no mesmo ambiente. Registrar tempo mediano, percentil 95 e leituras. Aceitar a otimização apenas com melhora mensurável e totais equivalentes às regras aprovadas.

## Sequência e autorização

1. Validar a matriz de acesso e executar 1A em ambiente de teste.
2. Projetar 1B e 1C junto com 3A. Apresentar custos, plano de migração e recuperação antes de alterar dados.
3. Executar 2A e 2B, depois 3B e 3C. Concluir 2C e revisar os fluxos completos.
4. Por etapa, executar `flutter analyze` e `flutter test`. Para Web, rotas ou recursos, executar `flutter build web --release`. Para regras, executar `npm run emulator:test:firestore`. Registrar resultados e compará-los com a base anterior.

**Publicação autorizada.** As regras ativas do Firestore foram verificadas após a publicação. A versão anterior permitia consultas anônimas de cadastros, e o portal antigo usava esse acesso. As novas regras bloqueiam essas consultas. O responsável autorizou o painel em produção com o portal em manutenção. O Firebase exigiu o plano Blaze para a função HTTP. Contratação de plano pago e migração dos dados reais continuam separadas. Em caso de falha, interromper a migração, manter restrições de acesso e retomar pelo último lote validado.

## Resultado da implementação local

O proprietário ativo de uma academia explicitamente ativa altera o Pix. Membros ativos continuam consultando a chave para cobrança, editando os campos públicos do perfil e reservando matrículas. O portal recebe a chave após autenticação. Alterações de status da academia e do vínculo continuam fora do aplicativo.

Após a reativação do portal, em **Alunos → menu do aluno → Ativar ou redefinir portal**, o proprietário confirma a identidade do aluno e entrega o código por canal privado. A emissão invalida o acesso anterior e cria ou atualiza a projeção sanitizada somente do aluno confirmado. O aluno escolhe **Ativar ou redefinir senha** no portal, digita a matrícula, o código de uso único e uma senha de 10 a 128 caracteres diferente da matrícula. Código válido por 15 minutos, bloqueio após cinco falhas por janela de 15 minutos, uma sessão por aluno por até uma hora. Na Web a sessão fica na aba e nos demais clientes fica em memória. A verificação de atividade ocorre no servidor ao entrar e restaurar. Uma tela já aberta pode manter dados carregados até o fim da sessão.

Os seis indicadores abrem detalhes de consulta da competência selecionada. A base do painel e das exportações mensais inclui alunos atualmente ativos com competência cobrável no período. Alunos arquivados ficam fora desses totais, mesmo nos meses anteriores. Os fechamentos históricos já salvos foram preservados. A inadimplência conta cada aluno com atraso uma vez. Saldo aberto inclui parcelas no prazo. A fila de cobrança segue o dia de hoje.

A lista usa um histórico por usuário e academia. Foram removidas a consulta paginada paralela da tela e a reconstrução geral das projeções do portal na abertura. As rotinas existentes para preencher matrículas e competências faltantes continuam trabalhando sobre registros incompletos. Alterações individuais gravam aluno e projeção em lote.

### Verificação

- `flutter analyze --no-pub` sem apontamentos e `flutter build web --release --no-pub --no-wasm-dry-run` concluído.
- `flutter test --no-pub` com 105 testes aprovados e uma medição opcional. Cobertura de cache, erro, recuperação, academia vazia, filtros, busca, rolagem, troca de sessão com 100 alunos, competência, centavos e geração do payload Pix. Painel e formulário em 320, 390 e 1260 px, claro e escuro, texto em 200% nos testes de widgets.
- Instalar dependências com `npm ci` na raiz e `npm ci --prefix functions`. Executar `npm run emulator:test:firestore` com Firebase CLI e Java disponíveis. Passaram 19 testes de regras e 4 do serviço com Firestore emulado no projeto demo-gympix. O segundo ensaio de migração na mesma base fez zero gravações. O teste do cliente Flutter usa HTTP simulado.
- `npm run emulator:test:portal` passou com os emuladores de Auth, Firestore e Functions em Node 22 e 24. No Node 22 a primeira descoberta da função excedeu os 10 segundos do CLI. A repetição passou com `$env:FUNCTIONS_DISCOVERY_TIMEOUT = "60"` na sessão local do PowerShell. Cobriu token do proprietário, emissão de código, ativação, entrada, restauração e revogação da sessão por HTTP local. A integração HTTPS no ambiente publicado e os dispositivos físicos ainda precisam de homologação.
- `flutter test --no-pub --dart-define=BENCHMARK=true test/dashboard_benchmark_test.dart` habilita a medição. A execução da suíte com essa opção passou em 106 testes. Amostra local de 21 pares alternados, 1.000 alunos sintéticos e 24 mensalidades vencidas por aluno, sem acesso à rede. O comparativo reproduz as duas varreduras anteriores e usa o mesmo modelo atualizado nos dois caminhos. Foram conferidos saldo, quantidade de devedores e previsto.

| Cálculo em memória | Mediana | P95 | Leituras Firestore |
|---|---:|---:|---:|
| Duas varreduras | 1.901 ms | 2.900 ms | 0 |
| Resumo compartilhado | 75 ms | 146 ms | 0 |

As medições são de cálculo local em testes Flutter no Windows. Latência da interface em produção, tráfego e leituras reais ainda não foram medidos.

### Custos e transição proposta

O backend novo usa Cloud Functions v2 em us-central1 com 512 MiB, concorrência 4 e limite configurado de 5 instâncias. Estimativas por transação bem-sucedida, antes de repetições, leituras de regras, verificações de identidade e tráfego.

| Operação | Leituras de documentos | Gravações |
|---|---:|---:|
| Emitir código | 4 | 2 |
| Ativar ou entrar | 5 | 1 |
| Restaurar | 5 | 0 |
| Sair ou registrar falha em conta existente | 4 | 1 |
| Lote com N alunos e L credenciais legadas | 2N + 1 | N + L + 1 |

Exemplo de 1.000 entradas e 1.000 restaurações bem-sucedidas por mês gera 10.000 leituras e 1.000 gravações, além de 2.000 chamadas. O valor em reais depende de região, franquias, volume, duração e faturamento do projeto. Confirmar esses dados e o orçamento antes de publicar.

1. Em homologação, validar a função HTTPS, token do proprietário, origens Web e QR em dispositivos. Conferir a URL configurável por `PORTAL_URL`. Conferir status de academias e vínculos, matrículas vazias ou duplicadas após normalização, projeções órfãs e campos legados. Preparar backup restrito, comunicar a redefinição obrigatória e confirmar o canal individual.
2. A opção `PORTAL_MAINTENANCE` vem ativada. Manter o bloqueio das leituras anônimas. Após habilitar o plano e publicar e validar a função `portal`, gerar o cliente com `--dart-define=PORTAL_MAINTENANCE=false` e validar a entrada antes de reabrir o portal. Até lá, publicar somente os componentes disponíveis, sem incluir Functions no deploy.
3. O ensaio em `functions/migration.js` aceita apenas o emulador local demo-gympix. Uma operação real exige preparar e revisar um executor administrativo separado. Usar lotes por academia, validar a contagem e os campos sanitizados, remover credenciais legadas e verificar projeções órfãs separadamente. O marcador `migrations/portal-v2` registra o último aluno e o fim da execução na mesma transação. As credenciais novas são independentes da projeção.
4. Em falha, interromper a distribuição de códigos, manter os bloqueios de leitura, corrigir inconsistências e retomar pelo marcador da academia. Se necessário restaurar dados cadastrais de backup controlado sem reativar senhas antigas. Acompanhar falhas, latência e consumo antes de ampliar a liberação.
