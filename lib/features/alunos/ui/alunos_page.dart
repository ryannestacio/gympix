import 'dart:async';
import '../../auth/providers/auth_providers.dart';
import 'widgets/alunos_sync.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/firestore_error_formatter.dart';
import '../../configuracoes/providers/config_providers.dart';
import '../../relatorios/ui/widgets/report_export_sheet.dart';
import '../controllers/alunos_actions_controller.dart';
import '../models/aluno.dart';
import '../providers/alunos_providers.dart';
import '../repository/alunos_repository.dart';
import '../services/telefone_whatsapp_service.dart' as whatsapp_phone;
import '../usecases/aluno_cadastro_input.dart';
import 'aluno_form_sheet.dart';
import 'widgets/aluno_card.dart';
import 'widgets/alunos_header_section.dart';
import 'widgets/fila_cobranca_sheet.dart';

class AlunosPage extends ConsumerWidget {
  const AlunosPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    return _ListaAlunos(key: ValueKey((session?.uid, session?.tenantId)));
  }
}

class _ListaAlunos extends ConsumerStatefulWidget {
  const _ListaAlunos({super.key});
  @override
  ConsumerState<_ListaAlunos> createState() => _AlunoListState();
}

class _AlunoListState extends ConsumerState<_ListaAlunos> {
  bool _openingForm = false;
  late final TextEditingController _buscaController;

  String _buscaAtiva = '';
  Timer? _debounceTimer;

  AlunosOrdenacao _ordenacao = AlunosOrdenacao.vencimento;

  int? _ultimoDiaVencimento;
  double? _ultimaMensalidade;
  @override
  void initState() {
    super.initState();
    _buscaController = TextEditingController();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _buscaController.dispose();
    super.dispose();
  }

  void _onBuscaChanged(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      setState(() => _buscaAtiva = value);
    });
  }

  List<Aluno> _getAlunosOrdenados(List<Aluno> alunos) {
    final busca = _buscaAtiva.trim().toLowerCase();
    final buscaDigitos = _somenteDigitos(busca);

    final filtrados = alunos.where((aluno) {
      if (busca.isEmpty) return true;
      final nome = aluno.nome.toLowerCase();
      final telefone = aluno.telefone.toLowerCase();
      final telefoneDigitos = _somenteDigitos(aluno.telefone);
      final matricula = (aluno.matricula ?? '').toLowerCase();
      final observacao = aluno.observacao.toLowerCase();
      final diaVencimentoStr = aluno.diaVencimento.toString();
      return nome.contains(busca) ||
          matricula.contains(busca) ||
          observacao.contains(busca) ||
          telefone.contains(busca) ||
          diaVencimentoStr == busca ||
          (buscaDigitos.isNotEmpty &&
              (telefoneDigitos.contains(buscaDigitos) ||
                  _somenteDigitos(matricula).contains(buscaDigitos)));
    }).toList();

    filtrados.sort((a, b) {
      final byNome = a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
      final byVencimento = a.diaVencimento.compareTo(b.diaVencimento);

      return switch (_ordenacao) {
        AlunosOrdenacao.vencimento => byVencimento != 0 ? byVencimento : byNome,
        AlunosOrdenacao.nome => byNome,
        AlunosOrdenacao.pagosPrimeiro => _compararPeso(
          _pesoPago(a),
          _pesoPago(b),
          byNome,
        ),
        AlunosOrdenacao.atrasadosPrimeiro => _compararPeso(
          _pesoAtraso(a),
          _pesoAtraso(b),
          byNome,
        ),
      };
    });
    return filtrados;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(pagamentosAcumuladosBackfillRunnerProvider);
    ref.watch(matriculasBackfillRunnerProvider);

    final historicoAsync = ref.watch(alunosHistoricoStreamProvider);
    if (semHistorico(historicoAsync)) {
      return AlunosIndisponiveis(historicoAsync);
    }
    final historico = historicoAsync.requireValue;
    final filtro = ref.watch(alunosFiltroProvider);
    final filtroCounts = ref.watch(alunosFiltroCountsProvider);
    final filaCobranca = ref.watch(filaHojeProvider);

    final alunos = _getAlunosOrdenados(ref.watch(alunosFiltradosProvider));
    final defaultMensalidade = ref
        .watch(defaultMensalidadeStreamProvider)
        .value;

    final screenWidth = MediaQuery.sizeOf(context).width;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: AlunosSync(historicoAsync)),
            SliverToBoxAdapter(
              child: AlunosHeaderSection(
                openingForm: _openingForm,
                onNovoAluno: () => _onNovoAluno(defaultMensalidade),
                onExportPdf: () => ReportExportSheet.show(context),
                onFilaCobranca: () =>
                    FilaCobrancaSheet.show(context, alunos: filaCobranca),
                pendingBillingCount: filaCobranca.length,
                buscaController: _buscaController,
                busca: _buscaAtiva,
                onBuscaChanged: _onBuscaChanged,
                onClearBusca: () {
                  _buscaController.clear();
                  setState(() => _buscaAtiva = '');
                },
                ordenacao: _ordenacao,
                onOrdenacaoChanged: (value) =>
                    setState(() => _ordenacao = value),
                filtro: filtro,
                filtroCounts: filtroCounts,
                onFiltroChanged: (v) {
                  ref.read(alunosFiltroProvider.notifier).select(v);
                },
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: screenWidth < 600 ? 16 : 32,
              ),
              sliver: alunos.isEmpty
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: EmptyAlunosState(
                          hasData: historico.isNotEmpty,
                          hasBusca: _buscaAtiva.trim().isNotEmpty,
                          onResetBusca: () {
                            _buscaController.clear();
                            setState(() {
                              _buscaAtiva = '';
                              _ordenacao = AlunosOrdenacao.vencimento;
                            });
                            ref
                                .read(alunosFiltroProvider.notifier)
                                .select(AlunoFiltro.todos);
                          },
                          onAdd: _openingForm
                              ? null
                              : () => _onNovoAluno(defaultMensalidade),
                        ),
                      ),
                    )
                  : SliverList(
                      delegate: SliverChildBuilderDelegate((context, i) {
                        return RepaintBoundary(
                          key: ValueKey(alunos[i].id),
                          child: AlunoCard(
                            alunoId: alunos[i].id,
                            defaultMensalidade: defaultMensalidade,
                            onSynced: () {},
                          ),
                        );
                      }, childCount: alunos.length),
                    ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  Future<void> _onNovoAluno(double? defaultMensalidade) async {
    if (_openingForm) return;

    setState(() => _openingForm = true);
    final alunos =
        ref.read(alunosHistoricoStreamProvider).value ?? const <Aluno>[];
    String seedMatricula;
    try {
      seedMatricula = await ref
          .read(alunosRepositoryProvider)
          .reserveNextMatricula(fallbackAlunos: alunos);
    } catch (_) {
      seedMatricula = AlunosRepository.calcularProximaMatriculaLocal(alunos);
    }
    final matriculasExistentes = alunos
        .map((a) => a.matricula?.trim())
        .whereType<String>()
        .toList();

    if (!mounted) return;
    final result = await AlunoFormSheet.show(
      context,
      title: 'Novo aluno',
      defaultMensalidade: defaultMensalidade,
      seedDiaVencimento: _ultimoDiaVencimento,
      seedMensalidade: _ultimaMensalidade,
      seedMatricula: seedMatricula,
      matriculasExistentes: matriculasExistentes,
    );
    if (mounted) setState(() => _openingForm = false);
    if (result == null) return;

    try {
      await ref
          .read(alunosActionsControllerProvider)
          .criarAluno(
            AlunoCadastroInput(
              nome: result.nome,
              telefone: result.telefone,
              observacao: result.observacao,
              diaVencimento: result.diaVencimento,
              mensalidade: result.mensalidade,
              pago: result.pago,
              matricula: result.matricula,
              mesesAtrasadosAnteriores: result.mesesAtrasadosAnteriores,
            ),
          );
      _ultimoDiaVencimento = result.diaVencimento;
      _ultimaMensalidade = result.mensalidade;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Aluno salvo com sucesso.'),
          action: SnackBarAction(
            label: 'Cadastro rápido',
            onPressed: () => _onNovoAluno(defaultMensalidade),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(formatFirestoreError(e))));
    }
  }
}

int _compararPeso(int pesoA, int pesoB, int fallback) {
  final compare = pesoB.compareTo(pesoA);
  return compare != 0 ? compare : fallback;
}

int _pesoPago(Aluno aluno) {
  if (aluno.pago) return 2;
  if (aluno.atrasado) return 0;
  return 1;
}

int _pesoAtraso(Aluno aluno) {
  if (aluno.atrasado) return 2;
  if (!aluno.pago) return 1;
  return 0;
}

String _somenteDigitos(String value) {
  return value.replaceAll(RegExp(r'\D'), '');
}

String? normalizarTelefoneWhatsApp(String telefone) {
  return whatsapp_phone.normalizarTelefoneWhatsApp(telefone);
}
