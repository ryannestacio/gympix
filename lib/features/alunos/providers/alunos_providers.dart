import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart'
    hide AsyncError, AsyncLoading, AsyncData, AsyncValue, Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/firebase_providers.dart';
import '../../auth/providers/auth_providers.dart';
import '../models/aluno.dart';
import '../models/dashboard_stats.dart';
import '../repository/alunos_repository.dart';
import '../services/vencimento_hoje_notification_service.dart';

export '../models/dashboard_stats.dart';

part 'alunos_providers.g.dart';

enum AlunoFiltro { todos, pagos, pendentes, atrasados, inativos }

/// Chaves já processadas por sessão para evitar varreduras repetidas de backfill a cada snapshot.
final Set<String> _executedSessionBackfills = <String>{};

class CompetenciaSelecionadaNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    ref.watch(authSessionProvider);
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

// Separar as instâncias evita reutilizar dados anteriores em falhas ou trocas de sessão.
final historicoPorSessaoProvider = StreamProvider.autoDispose
    .family<List<Aluno>, (String, String)>((ref, session) {
      return ref.watch(alunosRepositoryProvider).watchTodosAlunos();
    });

final alunosHistoricoStreamProvider =
    Provider.autoDispose<AsyncValue<List<Aluno>>>((ref) {
      final session = ref.watch(authSessionProvider);
      if (session == null) return const AsyncLoading();
      return ref.watch(
        historicoPorSessaoProvider((session.uid, session.tenantId)),
      );
    });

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
          ref.watch(alunosHistoricoStreamProvider).asData?.value ??
          const <Aluno>[];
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

final pagamentosAcumuladosBackfillRunnerProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  final session = ref.watch(authSessionProvider);
  final alunos =
      ref.watch(alunosHistoricoStreamProvider).asData?.value ?? const <Aluno>[];
  if (session == null ||
      alunos.isEmpty ||
      (alunos is AlunosSnapshot && (alunos.cache || alunos.pendente))) {
    return 0;
  }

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
      ref.watch(alunosHistoricoStreamProvider).asData?.value ?? const <Aluno>[];
  if (session == null ||
      alunos.isEmpty ||
      (alunos is AlunosSnapshot && (alunos.cache || alunos.pendente))) {
    return 0;
  }

  final hasMissingMatricula = alunos.any(
    (a) => a.matricula == null || a.matricula!.trim().isEmpty,
  );
  try {
    if (!hasMissingMatricula) return 0;
    return await ref
        .read(alunosRepositoryProvider)
        .backfillMatriculas(alunos: alunos);
  } catch (_) {
    return 0;
  }
});

// --- Filtro, contadores ao vivo e stats ---

@riverpod
class AlunosFiltro extends _$AlunosFiltro {
  @override
  AlunoFiltro build() {
    ref.watch(authSessionProvider);
    return AlunoFiltro.todos;
  }

  void select(AlunoFiltro value) {
    state = value;
  }
}

final gruposAlunosProvider = Provider.autoDispose((ref) {
  final lista = ref.watch(alunosHistoricoStreamProvider).requireValue;
  final stats = ref.watch(statsHojeProvider);
  final atrasados = stats.devedores.map((a) => a.id).toSet();
  final pendentes = stats.abertas.map((r) => r.aluno.id).toSet();
  final grupos = {for (final filtro in AlunoFiltro.values) filtro: <Aluno>[]};
  for (final aluno in lista) {
    if (!aluno.ativo) {
      grupos[AlunoFiltro.inativos]!.add(aluno);
      continue;
    }
    grupos[AlunoFiltro.todos]!.add(aluno);
    final filtro = atrasados.contains(aluno.id)
        ? AlunoFiltro.atrasados
        : pendentes.contains(aluno.id)
        ? AlunoFiltro.pendentes
        : AlunoFiltro.pagos;
    grupos[filtro]!.add(aluno);
  }
  return grupos;
});

final alunosFiltroCountsProvider = Provider.autoDispose(
  (ref) => ref
      .watch(gruposAlunosProvider)
      .map((f, alunos) => MapEntry(f, alunos.length)),
);

@riverpod
List<Aluno> alunosFiltrados(Ref ref) {
  return ref.watch(gruposAlunosProvider)[ref.watch(alunosFiltroProvider)]!;
}

final filaHojeProvider = Provider.autoDispose((ref) {
  final agora = ref.watch(hojeProvider);
  final stats = ref.watch(statsHojeProvider);
  final ids = stats.devedores.map((a) => a.id).toSet();
  return [
    for (final row in stats.mensais)
      if (ids.contains(row.aluno.id) ||
          (!row.pagamento.pago && row.pagamento.diaVencimento == agora.day))
        row.aluno,
  ]..sort((a, b) => a.diaVencimento.compareTo(b.diaVencimento));
});

final alunosFechamentoMesProvider = Provider.autoDispose<List<Aluno>>((ref) {
  final alunos =
      ref.watch(alunosHistoricoStreamProvider).asData?.value ?? const <Aluno>[];
  final referencia = ref.watch(competenciaSelecionadaProvider);
  final competencia = Aluno.competenciaAtual(referencia);
  final filtrados = alunos.where(
    (aluno) => aluno.ativo || aluno.pagamentos.containsKey(competencia),
  );

  return filtrados.toList()
    ..sort((a, b) => a.diaVencimento.compareTo(b.diaVencimento));
});

final hojeProvider = Provider.autoDispose((ref) {
  final now = DateTime.now();
  final timer = Timer(
    DateTime(now.year, now.month, now.day + 1).difference(now),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return now;
});

final statsHojeProvider = Provider.autoDispose((ref) {
  final now = ref.watch(hojeProvider);
  return buildDashboardStats(
    ref.watch(alunosHistoricoStreamProvider).requireValue,
    now,
    agora: now,
  );
});

@riverpod
DashboardStats dashboardStats(Ref ref) {
  final referencia = ref.watch(competenciaSelecionadaProvider);
  final now = ref.watch(hojeProvider);
  if (referencia.year == now.year && referencia.month == now.month) {
    return ref.watch(statsHojeProvider);
  }
  return buildDashboardStats(
    ref.watch(alunosHistoricoStreamProvider).requireValue,
    referencia,
    agora: now,
  );
}

final dashboardFechamentoStatsProvider = Provider.autoDispose<DashboardStats>((
  ref,
) {
  final alunos = ref.watch(alunosFechamentoMesProvider);
  final referencia = ref.watch(competenciaSelecionadaProvider);
  return buildDashboardStats(alunos, referencia);
});
