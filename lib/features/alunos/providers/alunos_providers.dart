import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    hide AsyncError, AsyncLoading, AsyncData, AsyncValue, Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/firebase_providers.dart';
import '../../auth/providers/auth_providers.dart';
import '../models/aluno.dart';
import '../repository/alunos_repository.dart';
import '../services/vencimento_hoje_notification_service.dart';

part 'alunos_providers.g.dart';

enum AlunoFiltro { todos, pagos, pendentes, atrasados, inativos }

/// Chaves já processadas por sessão para evitar varreduras repetidas de backfill a cada snapshot.
final Set<String> _executedSessionBackfills = <String>{};

class CompetenciaSelecionadaNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void select(DateTime value) {
    state = DateTime(value.year, value.month);
  }
}

final competenciaSelecionadaProvider =
    NotifierProvider.autoDispose<CompetenciaSelecionadaNotifier, DateTime>(
      CompetenciaSelecionadaNotifier.new,
    );

@riverpod
AlunosRepository alunosRepository(Ref ref) {
  final session = ref.watch(authSessionProvider);
  if (session == null) {
    throw StateError('Sessao invalida para acessar dados de alunos.');
  }
  return AlunosRepository(ref.watch(firestoreProvider), session.tenantId);
}

// --- Fonte única de stream em tempo real (evita múltiplos listeners duplicados no Firestore) ---

final alunosHistoricoStreamProvider = StreamProvider.autoDispose<List<Aluno>>((
  ref,
) {
  return ref.watch(alunosRepositoryProvider).watchTodosAlunos();
});

@riverpod
Stream<List<Aluno>> alunosStream(Ref ref) {
  // Deriva do stream único de histórico para não abrir um segundo listener completo no Firestore.
  final todosAsync = ref.watch(alunosHistoricoStreamProvider);
  return todosAsync.when(
    data: (todos) => Stream.value(todos.where((a) => a.ativo).toList()),
    loading: () => const Stream.empty(),
    error: Stream.error,
  );
}

/// Índice O(1) em memória por ID para evitar busca linear O(N) em cada card.
final alunosByIdProvider = Provider.autoDispose<Map<String, Aluno>>((ref) {
  final list = ref.watch(alunosHistoricoStreamProvider).value;
  if (list == null || list.isEmpty) return const <String, Aluno>{};
  return <String, Aluno>{for (final aluno in list) aluno.id: aluno};
});

/// Usa `.select` para que apenas o card do aluno alterado seja reconstruído.
final alunoProvider = Provider.family.autoDispose<Aluno?, String>((ref, id) {
  return ref.watch(alunosByIdProvider.select((map) => map[id]));
});

final vencimentoHojeNotificationServiceProvider =
    Provider<VencimentoHojeNotificationService>((ref) {
      return VencimentoHojeNotificationService();
    });

final vencimentoHojeNotificationRunnerProvider =
    FutureProvider.autoDispose<int>((ref) async {
      final alunos =
          ref.watch(alunosHistoricoStreamProvider).value ?? const <Aluno>[];
      if (alunos.isEmpty) return 0;

      final now = DateTime.now();
      final hoje = DateTime(now.year, now.month, now.day);
      final totalVencimentosHoje = alunos.where((aluno) {
        if (!aluno.ativo) return false;
        final pagamento = aluno.pagamentoDoMes(now);
        if (pagamento.status == PagamentoStatus.pago) return false;
        final vencimento = Aluno.dataVencimento(aluno.diaVencimento, now);
        return vencimento.year == hoje.year &&
            vencimento.month == hoje.month &&
            vencimento.day == hoje.day;
      }).length;

      if (totalVencimentosHoje <= 0) return 0;
      await ref
          .read(vencimentoHojeNotificationServiceProvider)
          .notifyDueToday(totalAlunos: totalVencimentosHoje, now: now);
      return totalVencimentosHoje;
    });

final pagamentosAcumuladosBackfillRunnerProvider =
    FutureProvider.autoDispose<int>((ref) async {
      final session = ref.watch(authSessionProvider);
      final alunos =
          ref.watch(alunosHistoricoStreamProvider).value ?? const <Aluno>[];
      if (session == null || alunos.isEmpty) return 0;

      final key =
          'pagamentos:${session.tenantId}:${Aluno.competenciaAtual()}:${alunos.length}';
      if (_executedSessionBackfills.contains(key)) return 0;

      try {
        final count = await ref
            .read(alunosRepositoryProvider)
            .backfillPagamentosAcumulados(alunos: alunos);
        _executedSessionBackfills.add(key);
        return count;
      } catch (_) {
        return 0;
      }
    });

final matriculasBackfillRunnerProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  final session = ref.watch(authSessionProvider);
  final alunos =
      ref.watch(alunosHistoricoStreamProvider).value ?? const <Aluno>[];
  if (session == null || alunos.isEmpty) return 0;

  final hasMissingMatricula = alunos.any(
    (a) => a.matricula == null || a.matricula!.trim().isEmpty,
  );
  final portalKey = 'portal:${session.tenantId}:${alunos.length}';

  try {
    var updated = 0;
    if (hasMissingMatricula) {
      updated += await ref
          .read(alunosRepositoryProvider)
          .backfillMatriculas(alunos: alunos);
    }
    if (!_executedSessionBackfills.contains(portalKey)) {
      await ref
          .read(alunosRepositoryProvider)
          .backfillPortalProjections(alunos: alunos);
      _executedSessionBackfills.add(portalKey);
    }
    return updated;
  } catch (_) {
    return 0;
  }
});

// --- Lista paginada com startAfterDocument ---

@riverpod
class AlunosPaginados extends _$AlunosPaginados {
  final List<Aluno> _alunos = [];
  final Set<String> _ids = {};
  DocumentSnapshot? _lastDoc;
  bool _hasMore = true;
  bool _loadingMore = false;

  @override
  AsyncValue<List<Aluno>> build({bool onlyActive = true}) {
    _alunos.clear();
    _ids.clear();
    _lastDoc = null;
    _hasMore = true;
    _loadingMore = false;

    ref.keepAlive();

    _loadNextPage();
    return const AsyncLoading();
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || state.isLoading) return;
    _loadingMore = true;
    await _loadNextPage();
    _loadingMore = false;
  }

  bool get hasMore => _hasMore && !_loadingMore;

  void refresh() {
    _alunos.clear();
    _ids.clear();
    _lastDoc = null;
    _hasMore = true;
    _loadingMore = false;
    _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    final repo = ref.read(alunosRepositoryProvider);
    try {
      var keepPaging = true;
      var hopCount = 0;
      while (keepPaging) {
        final page = await repo.fetchAlunosPage(
          startAfter: _lastDoc,
          onlyActive: onlyActive,
        );

        var addedAny = false;
        for (final aluno in page.alunos) {
          if (_ids.contains(aluno.id)) continue;
          _ids.add(aluno.id);
          _alunos.add(aluno);
          addedAny = true;
        }

        _lastDoc = page.lastDoc;
        _hasMore = page.hasMore;
        hopCount++;

        keepPaging = onlyActive && !addedAny && _hasMore && hopCount < 40;
      }

      state = AsyncData(_alunos.toList());
    } catch (e, st) {
      if (_alunos.isEmpty) {
        state = AsyncError(e, st);
      } else {
        state = AsyncData(_alunos.toList());
      }
    }
  }
}

// --- Filtro, contadores ao vivo e stats ---

@riverpod
class AlunosFiltro extends _$AlunosFiltro {
  @override
  AlunoFiltro build() => AlunoFiltro.todos;

  void select(AlunoFiltro value) {
    state = value;
  }
}

/// Contadores ao vivo por filtro para exibição nos chips de AlunosPage.
final alunosFiltroCountsProvider =
    Provider.autoDispose<Map<AlunoFiltro, int>>((ref) {
      final alunos =
          ref.watch(alunosHistoricoStreamProvider).value ?? const <Aluno>[];
      if (alunos.isEmpty) {
        return const {
          AlunoFiltro.todos: 0,
          AlunoFiltro.pagos: 0,
          AlunoFiltro.pendentes: 0,
          AlunoFiltro.atrasados: 0,
          AlunoFiltro.inativos: 0,
        };
      }

      final referencia = DateTime.now();
      final competenciaAtual = Aluno.competenciaAtual(referencia);
      final referenciaStatus = Aluno.referenciaStatusDaCompetencia(referencia);

      var ativosCount = 0;
      var pagosCount = 0;
      var pendentesCount = 0;
      var atrasadosCount = 0;
      var inativosCount = 0;

      for (final a in alunos) {
        if (!a.ativo) {
          inativosCount++;
          continue;
        }
        ativosCount++;
        final emAbertoTotal = a.totalCompetenciasEmAbertoAte(
          referencia,
          referenciaStatus: referenciaStatus,
        );
        if (emAbertoTotal == 0) {
          pagosCount++;
          continue;
        }
        final pagamentoAtual = a.pagamentoDaCompetencia(
          competenciaAtual,
          referenciaStatus: referenciaStatus,
        );
        final soCompetenciaAtual = !pagamentoAtual.pago && emAbertoTotal == 1;
        if (pagamentoAtual.status == PagamentoStatus.pendente &&
            soCompetenciaAtual) {
          pendentesCount++;
        } else {
          atrasadosCount++;
        }
      }

      return {
        AlunoFiltro.todos: ativosCount,
        AlunoFiltro.pagos: pagosCount,
        AlunoFiltro.pendentes: pendentesCount,
        AlunoFiltro.atrasados: atrasadosCount,
        AlunoFiltro.inativos: inativosCount,
      };
    });

@riverpod
List<Aluno> alunosFiltrados(Ref ref) {
  final filtro = ref.watch(alunosFiltroProvider);
  final alunosAsync = ref.watch(alunosHistoricoStreamProvider);
  final alunos = alunosAsync.value ?? const <Aluno>[];
  final ativos = alunos.where((a) => a.ativo).toList();
  final referencia = DateTime.now();
  final competenciaAtual = Aluno.competenciaAtual(referencia);
  final referenciaStatus = Aluno.referenciaStatusDaCompetencia(referencia);

  final filtrados = switch (filtro) {
    AlunoFiltro.todos => ativos,
    AlunoFiltro.pagos =>
      ativos
          .where(
            (a) => !a.temEmAbertoAte(
              referencia,
              referenciaStatus: referenciaStatus,
            ),
          )
          .toList(),
    AlunoFiltro.pendentes => ativos.where((a) {
      final pagamentoAtual = a.pagamentoDaCompetencia(
        competenciaAtual,
        referenciaStatus: referenciaStatus,
      );
      final emAbertoTotal = a.totalCompetenciasEmAbertoAte(
        referencia,
        referenciaStatus: referenciaStatus,
      );
      final soCompetenciaAtual = !pagamentoAtual.pago && emAbertoTotal == 1;
      return pagamentoAtual.status == PagamentoStatus.pendente &&
          soCompetenciaAtual;
    }).toList(),
    AlunoFiltro.atrasados => ativos.where((a) {
      final pagamentoAtual = a.pagamentoDaCompetencia(
        competenciaAtual,
        referenciaStatus: referenciaStatus,
      );
      final emAbertoTotal = a.totalCompetenciasEmAbertoAte(
        referencia,
        referenciaStatus: referenciaStatus,
      );
      final possuiPendenciaAnterior =
          emAbertoTotal > (pagamentoAtual.pago ? 0 : 1);
      return pagamentoAtual.status == PagamentoStatus.atrasado ||
          possuiPendenciaAnterior;
    }).toList(),
    AlunoFiltro.inativos => alunos.where((a) => !a.ativo).toList(),
  };

  filtrados.sort((a, b) => a.diaVencimento.compareTo(b.diaVencimento));
  return filtrados;
}

class DashboardStats {
  const DashboardStats({
    required this.totalAlunos,
    required this.pendentes,
    required this.atrasados,
    required this.recebidoMes,
    required this.previstoMes,
    required this.emAbertoAcumulado,
    required this.inadimplenciaPercent,
  });

  final int totalAlunos;
  final int pendentes;
  final int atrasados;
  final double recebidoMes;
  final double previstoMes;
  final double emAbertoAcumulado;
  final double inadimplenciaPercent;
}

final alunosFechamentoMesProvider = Provider.autoDispose<List<Aluno>>((ref) {
  final alunos =
      ref.watch(alunosHistoricoStreamProvider).value ?? const <Aluno>[];
  final referencia = ref.watch(competenciaSelecionadaProvider);
  final competencia = Aluno.competenciaAtual(referencia);
  final filtrados = alunos.where(
    (aluno) => aluno.ativo || aluno.pagamentos.containsKey(competencia),
  );

  return filtrados.toList()
    ..sort((a, b) => a.diaVencimento.compareTo(b.diaVencimento));
});

@riverpod
DashboardStats dashboardStats(Ref ref) {
  final alunos = ref.watch(alunosStreamProvider).value ?? const <Aluno>[];
  final referencia = ref.watch(competenciaSelecionadaProvider);
  return _buildDashboardStats(alunos, referencia);
}

final dashboardFechamentoStatsProvider = Provider.autoDispose<DashboardStats>((
  ref,
) {
  final alunos = ref.watch(alunosFechamentoMesProvider);
  final referencia = ref.watch(competenciaSelecionadaProvider);
  return _buildDashboardStats(alunos, referencia);
});

DashboardStats _buildDashboardStats(List<Aluno> alunos, DateTime referencia) {
  final ativos = alunos.where((a) => a.ativo).toList();
  final competencia = Aluno.competenciaAtual(referencia);
  final referenciaStatus = Aluno.referenciaStatusDaCompetencia(referencia);
  final pagamentosMes = ativos
      .map(
        (a) => a.pagamentoDaCompetencia(
          competencia,
          referenciaStatus: referenciaStatus,
        ),
      )
      .toList();

  final pendentes = pagamentosMes
      .where((p) => p.status == PagamentoStatus.pendente)
      .length;
  final atrasados = pagamentosMes
      .where((p) => p.status == PagamentoStatus.atrasado)
      .length;
  final recebidos = pagamentosMes
      .where((p) => p.status == PagamentoStatus.pago)
      .toList();

  final recebidoMes = recebidos.fold<double>(0, (s, p) => s + p.valor);
  final previstoMes = pagamentosMes.fold<double>(0, (s, p) => s + p.valor);
  final emAbertoAcumulado = ativos.fold<double>(
    0,
    (total, aluno) =>
        total +
        aluno.valorEmAbertoAte(referencia, referenciaStatus: referenciaStatus),
  );
  final inadimplentesAcumulados = ativos
      .where(
        (aluno) => aluno.temEmAbertoAte(
          referencia,
          referenciaStatus: referenciaStatus,
        ),
      )
      .length;
  final inadimplenciaPercent = ativos.isEmpty
      ? 0.0
      : (inadimplentesAcumulados / ativos.length) * 100.0;
  return DashboardStats(
    totalAlunos: ativos.length,
    pendentes: pendentes,
    atrasados: atrasados,
    recebidoMes: recebidoMes,
    previstoMes: previstoMes,
    emAbertoAcumulado: emAbertoAcumulado,
    inadimplenciaPercent: inadimplenciaPercent,
  );
}
