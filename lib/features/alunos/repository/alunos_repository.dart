import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/firestore_fields.dart';
import '../../../core/constants/firestore_paths.dart';
import '../../../core/utils/firestore_retry_policy.dart';
import '../../../core/utils/password_hasher.dart';
import '../models/aluno.dart';
import 'aluno_mapper.dart';

/// Resultado de uma consulta paginada.
class AlunoPageResult {
  const AlunoPageResult({
    required this.alunos,
    required this.lastDoc,
    required this.hasMore,
  });

  final List<Aluno> alunos;
  final DocumentSnapshot? lastDoc;
  final bool hasMore;
}

class AlunosRepository {
  AlunosRepository(this._db, this._tenantId, {RetryPolicy? retryPolicy})
    : _retryPolicy = retryPolicy ?? RetryPolicy.critical;

  final FirebaseFirestore _db;
  final String _tenantId;
  final RetryPolicy _retryPolicy;
  Future<int>? _backfillInFlight;
  Future<int>? _portalBackfillInFlight;

  static const int defaultPageSize = 20;
  static const int _maxBatchOperations = 400;

  CollectionReference<Map<String, dynamic>> get _alunosCol =>
      FirestoreRefs.tenantAlunos(_db, _tenantId);

  CollectionReference<Map<String, dynamic>> get _portalCol =>
      FirestoreRefs.tenantPortalAlunos(_db, _tenantId);

  DocumentReference<Map<String, dynamic>> get _tenantRef =>
      FirestoreRefs.tenantDoc(_db, _tenantId);

  /// Calcula a próxima matrícula sequencial a partir de uma coleção local.
  static String calcularProximaMatriculaLocal(Iterable<Aluno> alunos) {
    var maxMatriculaInt = 0;
    for (final a in alunos) {
      if (a.matricula != null && a.matricula!.trim().isNotEmpty) {
        final parsed = int.tryParse(a.matricula!.replaceAll(RegExp(r'\D'), ''));
        if (parsed != null && parsed > maxMatriculaInt) {
          maxMatriculaInt = parsed;
        }
      }
    }
    return (maxMatriculaInt + 1).toString().padLeft(4, '0');
  }

  /// Reserva atomicamente a próxima matrícula no documento do tenant, com fallback offline.
  Future<String> reserveNextMatricula({
    required Iterable<Aluno> fallbackAlunos,
  }) async {
    var localMax = 0;
    for (final a in fallbackAlunos) {
      if (a.matricula != null && a.matricula!.trim().isNotEmpty) {
        final parsed = int.tryParse(a.matricula!.replaceAll(RegExp(r'\D'), ''));
        if (parsed != null && parsed > localMax) {
          localMax = parsed;
        }
      }
    }

    try {
      final nextInt = await _db.runTransaction<int>((tx) async {
        final snap = await tx.get(_tenantRef);
        final data = snap.data();
        final currentCounter = (data?['nextMatriculaCounter'] is num)
            ? (data!['nextMatriculaCounter'] as num).toInt()
            : 0;
        final base = currentCounter > localMax ? currentCounter : localMax;
        final reserved = base + 1;
        if (snap.exists) {
          tx.update(_tenantRef, {
            'nextMatriculaCounter': reserved,
            FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
          });
        }
        return reserved;
      });
      return nextInt.toString().padLeft(4, '0');
    } catch (_) {
      return (localMax + 1).toString().padLeft(4, '0');
    }
  }

  // --- Real-time streams ---

  Stream<List<Aluno>> watchAlunos() {
    return watchAlunosAtivos();
  }

  Stream<List<Aluno>> watchAlunosAtivos() {
    return _watchAlunos(onlyActive: true);
  }

  Stream<List<Aluno>> watchTodosAlunos() {
    return _watchAlunos();
  }

  Stream<List<Aluno>> _watchAlunos({bool onlyActive = false}) {
    return _alunosCol
        .orderBy('diaVencimento')
        .orderBy(FieldPath.documentId)
        .snapshots()
        .map((snap) {
          final alunos = snap.docs.map(AlunoMapper.fromDoc).toList();
          if (!onlyActive) return alunos;
          return alunos.where((aluno) => aluno.ativo).toList();
        });
  }

  // --- Paginação com startAfterDocument e filtro server-side ---

  Future<AlunoPageResult> fetchAlunosPage({
    DocumentSnapshot? startAfter,
    int? limit,
    bool onlyActive = false,
  }) async {
    final pageSize = limit ?? defaultPageSize;

    if (onlyActive) {
      try {
        Query<Map<String, dynamic>> activeQuery = _alunosCol
            .where(FirestoreFields.ativo, isEqualTo: true)
            .orderBy('diaVencimento')
            .orderBy(FieldPath.documentId)
            .limit(pageSize);

        if (startAfter != null) {
          activeQuery = activeQuery.startAfterDocument(startAfter);
        }

        final snap = await _retryPolicy.execute(() => activeQuery.get());
        final alunos = snap.docs.map(AlunoMapper.fromDoc).toList();
        final lastDoc = snap.docs.isNotEmpty ? snap.docs.last : null;
        final hasMore = snap.size >= pageSize;
        return AlunoPageResult(
          alunos: alunos,
          lastDoc: lastDoc,
          hasMore: hasMore,
        );
      } on FirebaseException catch (e) {
        // Caso o índice composto ainda esteja sendo construído no Firestore,
        // cai automaticamente para a consulta compatível filtrada em memória.
        if (e.code != 'failed-precondition') rethrow;
      }
    }

    Query<Map<String, dynamic>> query = _alunosCol
        .orderBy('diaVencimento')
        .orderBy(FieldPath.documentId)
        .limit(pageSize);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snap = await _retryPolicy.execute(() => query.get());
    final alunos = snap.docs.map(AlunoMapper.fromDoc).toList();

    if (onlyActive) {
      return _activeAlunosFromQueryResult(alunos, snap, pageSize);
    }

    final lastDoc = snap.docs.isNotEmpty ? snap.docs.last : null;
    final hasMore = snap.size >= pageSize;

    return AlunoPageResult(alunos: alunos, lastDoc: lastDoc, hasMore: hasMore);
  }

  AlunoPageResult _activeAlunosFromQueryResult(
    List<Aluno> alunos,
    QuerySnapshot<Map<String, dynamic>> snap,
    int requestedPageSize,
  ) {
    final ativos = alunos.where((a) => a.ativo).toList();
    final lastDoc = snap.docs.isNotEmpty ? snap.docs.last : null;
    final hasMore = snap.size >= requestedPageSize;
    return AlunoPageResult(alunos: ativos, lastDoc: lastDoc, hasMore: hasMore);
  }

  // --- Escritas com sincronização atômica do espelho portal_alunos ---

  void _stagePortalProjection(
    WriteBatch batch,
    Aluno aluno, {
    String? previousMatricula,
  }) {
    final oldKey = previousMatricula == null || previousMatricula.trim().isEmpty
        ? null
        : PasswordHasher.normalizeMatriculaKey(previousMatricula);
    final newKey = aluno.matricula == null || aluno.matricula!.trim().isEmpty
        ? null
        : PasswordHasher.normalizeMatriculaKey(aluno.matricula!);

    if (oldKey != null && oldKey != newKey) {
      batch.delete(_portalCol.doc(oldKey));
    }

    final projection = AlunoMapper.toPortalFirestore(
      aluno,
      tenantId: _tenantId,
    );
    if (newKey != null && projection != null) {
      batch.set(_portalCol.doc(newKey), projection, SetOptions(merge: true));
    }
  }

  Future<void> createAluno({
    required String nome,
    required String telefone,
    required String observacao,
    required int diaVencimento,
    required double mensalidade,
    required bool pago,
    String? matricula,
    String? senha,
    int mesesAtrasadosAnteriores = 0,
  }) {
    final mapPagamentos = <String, PagamentoMensal>{};
    final now = DateTime.now();

    // 1. Mês atual
    final competenciaAtual = Aluno.competenciaAtual();
    final diaVencimentoEfetivoAtual = Aluno.diaVencimentoEfetivo(
      diaVencimento,
      now,
    );
    final statusAtual = pago
        ? PagamentoStatus.pago
        : (now.day > diaVencimentoEfetivoAtual
              ? PagamentoStatus.atrasado
              : PagamentoStatus.pendente);

    mapPagamentos[competenciaAtual] = PagamentoMensal(
      competencia: competenciaAtual,
      valor: mensalidade,
      status: statusAtual,
      diaVencimento: diaVencimentoEfetivoAtual,
      pagoEm: pago ? now : null,
    );

    // 2. Meses anteriores atrasados
    for (var i = 1; i <= mesesAtrasadosAnteriores; i++) {
      final pastDate = DateTime(now.year, now.month - i, 1);
      final compPast = Aluno.competenciaAtual(pastDate);
      final diaVencimentoEfetivoPast = Aluno.diaVencimentoEfetivo(
        diaVencimento,
        pastDate,
      );

      mapPagamentos[compPast] = PagamentoMensal(
        competencia: compPast,
        valor: mensalidade,
        status: PagamentoStatus.atrasado,
        diaVencimento: diaVencimentoEfetivoPast,
        pagoEm: null,
      );
    }

    final cleanMatricula = matricula?.trim().isEmpty == true
        ? null
        : matricula?.trim();
    final effectiveRawSenha = (senha ?? '').trim().isEmpty
        ? cleanMatricula
        : senha!.trim();
    final computedHash =
        (cleanMatricula != null &&
            effectiveRawSenha != null &&
            effectiveRawSenha.isNotEmpty)
        ? PasswordHasher.hashPortalPassword(
            tenantId: _tenantId,
            matricula: cleanMatricula,
            senha: effectiveRawSenha,
          )
        : null;

    final docRef = _alunosCol.doc();
    final novo = Aluno(
      id: docRef.id,
      nome: nome.trim(),
      telefone: telefone.trim(),
      observacao: observacao.trim(),
      diaVencimento: diaVencimento,
      mensalidade: mensalidade,
      criadoEm: now,
      pagamentos: mapPagamentos,
      pagoLegado: null,
      matricula: cleanMatricula,
      senha: senha,
      senhaHash: computedHash,
      tenantId: _tenantId,
    );

    final payload = {
      ...AlunoMapper.toFirestoreCreate(novo),
      FirestoreFields.tenantId: _tenantId,
      FirestoreFields.docType: FirestoreDocTypes.aluno,
    };

    return _retryPolicy.execute(() async {
      final batch = _db.batch();
      batch.set(docRef, payload);
      _stagePortalProjection(batch, novo);
      await batch.commit();
    });
  }

  Future<void> updateAluno(Aluno aluno, {String? previousMatricula}) {
    final cleanMatricula = aluno.matricula?.trim();
    final effectiveRawSenha = (aluno.senha ?? '').trim().isEmpty
        ? cleanMatricula
        : aluno.senha!.trim();
    final computedHash =
        (cleanMatricula != null &&
            cleanMatricula.isNotEmpty &&
            effectiveRawSenha != null &&
            effectiveRawSenha.isNotEmpty)
        ? (PasswordHasher.isHashed(effectiveRawSenha)
              ? effectiveRawSenha
              : PasswordHasher.hashPortalPassword(
                  tenantId: _tenantId,
                  matricula: cleanMatricula,
                  senha: effectiveRawSenha,
                ))
        : aluno.senhaHash;

    final alunoWithHash = aluno.copyWith(senhaHash: computedHash);

    final data = {
      ...AlunoMapper.toFirestoreUpdate(alunoWithHash),
      FirestoreFields.status: alunoWithHash.ativo
          ? FirestoreStatus.ativo
          : FirestoreStatus.arquivado,
      FirestoreFields.tenantId: _tenantId,
    };

    return _retryPolicy.execute(() async {
      final batch = _db.batch();
      batch.update(_alunosCol.doc(alunoWithHash.id), data);
      _stagePortalProjection(
        batch,
        alunoWithHash,
        previousMatricula: previousMatricula,
      );
      await batch.commit();
    });
  }

  Future<void> syncPagamentoDoMesAtual(Aluno aluno) {
    final competencia = Aluno.competenciaAtual();
    final pagamento = aluno.pagamentoDoMesSincronizadoComCadastro();
    final pagamentoMap = {
      ...AlunoMapper.pagamentoToFirestore(pagamento),
      'atualizadoEm': FieldValue.serverTimestamp(),
    };
    final data = {
      'pagamentos.$competencia': pagamentoMap,
      'pago': pagamento.pago,
      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };

    final updatedPagamentos = Map<String, PagamentoMensal>.from(
      aluno.pagamentos,
    )..[competencia] = pagamento;
    final updatedAluno = aluno.copyWith(pagamentos: updatedPagamentos);

    return _retryPolicy.execute(() async {
      final batch = _db.batch();
      batch.update(_alunosCol.doc(aluno.id), data);
      _stagePortalProjection(batch, updatedAluno);
      await batch.commit();
    });
  }

  Future<void> archiveAluno(String id, {String? matricula}) {
    return _retryPolicy.execute(() async {
      var resolvedMatricula = matricula?.trim();
      if (resolvedMatricula == null || resolvedMatricula.isEmpty) {
        final snap = await _alunosCol.doc(id).get();
        resolvedMatricula = (snap.data()?['matricula'] as String?)?.trim();
      }
      final batch = _db.batch();
      batch.update(_alunosCol.doc(id), {
        FirestoreFields.ativo: false,
        FirestoreFields.status: FirestoreStatus.arquivado,
        FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
        'arquivadoEm': FieldValue.serverTimestamp(),
      });
      if (resolvedMatricula != null && resolvedMatricula.isNotEmpty) {
        final key = PasswordHasher.normalizeMatriculaKey(resolvedMatricula);
        batch.set(_portalCol.doc(key), {
          FirestoreFields.ativo: false,
          FirestoreFields.status: FirestoreStatus.arquivado,
          FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
          'arquivadoEm': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      await batch.commit();
    });
  }

  Future<void> unarchiveAluno(String id, {String? matricula}) {
    return _retryPolicy.execute(() async {
      var resolvedMatricula = matricula?.trim();
      if (resolvedMatricula == null || resolvedMatricula.isEmpty) {
        final snap = await _alunosCol.doc(id).get();
        resolvedMatricula = (snap.data()?['matricula'] as String?)?.trim();
      }
      final batch = _db.batch();
      batch.update(_alunosCol.doc(id), {
        FirestoreFields.ativo: true,
        FirestoreFields.status: FirestoreStatus.ativo,
        FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
        'arquivadoEm': null,
      });
      if (resolvedMatricula != null && resolvedMatricula.isNotEmpty) {
        final key = PasswordHasher.normalizeMatriculaKey(resolvedMatricula);
        batch.set(_portalCol.doc(key), {
          FirestoreFields.ativo: true,
          FirestoreFields.status: FirestoreStatus.ativo,
          FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
          'arquivadoEm': null,
        }, SetOptions(merge: true));
      }
      await batch.commit();
    });
  }

  Future<void> setPago({
    required Aluno aluno,
    required bool pago,
    double? valor,
    String? comprovanteUrl,
    String? observacao,
    DateTime? pagoEm,
  }) {
    final competencia = Aluno.competenciaAtual();
    final now = DateTime.now();
    final valorMensal =
        valor ?? aluno.pagamentos[competencia]?.valor ?? aluno.mensalidade;
    final diaVencimentoEfetivo = Aluno.diaVencimentoEfetivo(
      aluno.diaVencimento,
      now,
    );
    final status = pago
        ? PagamentoStatus.pago
        : (now.day > diaVencimentoEfetivo
              ? PagamentoStatus.atrasado
              : PagamentoStatus.pendente);

    final pagamento = PagamentoMensal(
      competencia: competencia,
      valor: valorMensal,
      status: status,
      diaVencimento: diaVencimentoEfetivo,
      pagoEm: pago ? (pagoEm ?? now) : null,
      comprovanteUrl: pago ? comprovanteUrl?.trim() : null,
      observacao: pago ? observacao?.trim() : null,
    );

    final data = {
      'pagamentos.$competencia': {
        ...AlunoMapper.pagamentoToFirestore(pagamento),
        'atualizadoEm': FieldValue.serverTimestamp(),
      },
      'pago': pago,
      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };

    final updatedPagamentos = Map<String, PagamentoMensal>.from(
      aluno.pagamentos,
    )..[competencia] = pagamento;
    final updatedAluno = aluno.copyWith(pagamentos: updatedPagamentos);

    return _retryPolicy.execute(() async {
      final batch = _db.batch();
      batch.update(_alunosCol.doc(aluno.id), data);
      _stagePortalProjection(batch, updatedAluno);
      await batch.commit();
    });
  }

  Future<void> registrarCompetenciaAvulsa({
    required Aluno aluno,
    required String competencia,
    required PagamentoStatus status,
    required double valor,
    DateTime? pagoEm,
    String? comprovanteUrl,
    String? observacao,
  }) {
    final refDate = Aluno.tryParseCompetencia(competencia) ?? DateTime.now();
    final diaVencimentoEfetivo = Aluno.diaVencimentoEfetivo(
      aluno.diaVencimento,
      refDate,
    );

    final pagamento = PagamentoMensal(
      competencia: competencia,
      valor: valor,
      status: status,
      diaVencimento: diaVencimentoEfetivo,
      pagoEm: status == PagamentoStatus.pago
          ? (pagoEm ?? DateTime.now())
          : null,
      comprovanteUrl: status == PagamentoStatus.pago
          ? comprovanteUrl?.trim()
          : null,
      observacao: status == PagamentoStatus.pago ? observacao?.trim() : null,
    );

    final data = {
      'pagamentos.$competencia': {
        ...AlunoMapper.pagamentoToFirestore(pagamento),
        'atualizadoEm': FieldValue.serverTimestamp(),
      },
      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };

    final updatedPagamentos = Map<String, PagamentoMensal>.from(
      aluno.pagamentos,
    )..[competencia] = pagamento;
    final updatedAluno = aluno.copyWith(pagamentos: updatedPagamentos);

    return _retryPolicy.execute(() async {
      final batch = _db.batch();
      batch.update(_alunosCol.doc(aluno.id), data);
      _stagePortalProjection(batch, updatedAluno);
      await batch.commit();
    });
  }

  Future<void> quitarPendenciasAcumuladas({
    required Aluno aluno,
    DateTime? referencia,
    DateTime? pagoEm,
    String? comprovanteUrl,
    String? observacao,
  }) async {
    final now = pagoEm ?? DateTime.now();
    final referenciaBase = referencia ?? now;
    final pendencias = aluno
        .pagamentosAte(referenciaBase, referenciaStatus: now)
        .where((pagamento) => !pagamento.pago)
        .toList();
    if (pendencias.isEmpty) return;

    final data = <String, Object?>{};
    final updatedPagamentos = Map<String, PagamentoMensal>.from(
      aluno.pagamentos,
    );
    for (final pendencia in pendencias) {
      final pagamentoQuitado = pendencia.copyWith(
        status: PagamentoStatus.pago,
        pagoEm: now,
        comprovanteUrl: comprovanteUrl?.trim(),
        observacao: observacao?.trim(),
      );
      updatedPagamentos[pendencia.competencia] = pagamentoQuitado;
      data['pagamentos.${pendencia.competencia}'] = {
        ...AlunoMapper.pagamentoToFirestore(pagamentoQuitado),
        'atualizadoEm': FieldValue.serverTimestamp(),
      };
    }

    final competenciaAtual = Aluno.competenciaAtual(referenciaBase);
    final competenciaAtualCobravel = aluno
        .competenciasCobraveisAte(referenciaBase)
        .contains(competenciaAtual);
    if (competenciaAtualCobravel) {
      final quitouMesAtual = pendencias.any(
        (pagamento) => pagamento.competencia == competenciaAtual,
      );
      final pagoMesAtual = quitouMesAtual
          ? true
          : aluno
                .pagamentoDaCompetencia(competenciaAtual, referenciaStatus: now)
                .pago;
      data['pago'] = pagoMesAtual;
    }
    data[FirestoreFields.updatedAt] = FieldValue.serverTimestamp();

    final updatedAluno = aluno.copyWith(pagamentos: updatedPagamentos);

    await _retryPolicy.execute(() async {
      final batch = _db.batch();
      batch.update(_alunosCol.doc(aluno.id), data);
      _stagePortalProjection(batch, updatedAluno);
      await batch.commit();
    });
  }

  // --- Backfills otimizados com WriteBatch ---

  Future<int> backfillPagamentosAcumulados({
    required Iterable<Aluno> alunos,
    DateTime? referencia,
    DateTime? agora,
  }) {
    final running = _backfillInFlight;
    if (running != null) return running;

    late final Future<int> future;
    future =
        _executarBackfillPagamentosAcumulados(
          alunos: alunos,
          referencia: referencia,
          agora: agora,
        ).whenComplete(() {
          if (identical(_backfillInFlight, future)) {
            _backfillInFlight = null;
          }
        });
    _backfillInFlight = future;
    return future;
  }

  Future<int> _executarBackfillPagamentosAcumulados({
    required Iterable<Aluno> alunos,
    DateTime? referencia,
    DateTime? agora,
  }) async {
    final referenciaBase = referencia ?? DateTime.now();
    final now = agora ?? DateTime.now();
    var totalCompetenciasPersistidas = 0;

    var batch = _db.batch();
    var opsInBatch = 0;

    Future<void> flushBatch() async {
      if (opsInBatch == 0) return;
      final currentBatch = batch;
      await _retryPolicy.execute(currentBatch.commit);
      batch = _db.batch();
      opsInBatch = 0;
    }

    for (final aluno in alunos) {
      final pagamentosFaltantes = _pagamentosFaltantesAte(
        aluno,
        referencia: referenciaBase,
        agora: now,
      );
      if (pagamentosFaltantes.isEmpty) continue;

      final data = <String, Object?>{};
      final updatedPagamentos = Map<String, PagamentoMensal>.from(
        aluno.pagamentos,
      );
      for (final entry in pagamentosFaltantes.entries) {
        updatedPagamentos[entry.key] = entry.value;
        data['pagamentos.${entry.key}'] = {
          ...AlunoMapper.pagamentoToFirestore(entry.value),
          'atualizadoEm': FieldValue.serverTimestamp(),
        };
      }

      final competenciaAtual = Aluno.competenciaAtual(referenciaBase);
      if (pagamentosFaltantes.containsKey(competenciaAtual)) {
        data['pago'] = pagamentosFaltantes[competenciaAtual]!.pago;
      }
      data[FirestoreFields.updatedAt] = FieldValue.serverTimestamp();

      batch.update(_alunosCol.doc(aluno.id), data);
      opsInBatch++;

      final updatedAluno = aluno.copyWith(pagamentos: updatedPagamentos);
      if (updatedAluno.matricula != null &&
          updatedAluno.matricula!.trim().isNotEmpty) {
        _stagePortalProjection(batch, updatedAluno);
        opsInBatch++;
      }

      totalCompetenciasPersistidas += pagamentosFaltantes.length;

      if (opsInBatch >= _maxBatchOperations) {
        await flushBatch();
      }
    }

    await flushBatch();
    return totalCompetenciasPersistidas;
  }

  Map<String, PagamentoMensal> _pagamentosFaltantesAte(
    Aluno aluno, {
    required DateTime referencia,
    required DateTime agora,
  }) {
    final faltantes = <String, PagamentoMensal>{};
    final competencias = aluno.competenciasCobraveisAte(referencia);

    for (final competencia in competencias) {
      if (aluno.pagamentos.containsKey(competencia)) continue;
      final referenciaCompetencia =
          Aluno.tryParseCompetencia(competencia) ?? referencia;
      final referenciaStatus = Aluno.referenciaStatusDaCompetencia(
        referenciaCompetencia,
        agora: agora,
      );
      faltantes[competencia] = aluno.pagamentoDaCompetencia(
        competencia,
        referenciaStatus: referenciaStatus,
      );
    }

    return faltantes;
  }

  Future<int> backfillMatriculas({required Iterable<Aluno> alunos}) async {
    final semMatricula = alunos
        .where((a) => a.matricula == null || a.matricula!.trim().isEmpty)
        .toList();
    if (semMatricula.isEmpty) return 0;

    final todosOrdenados = alunos.toList()
      ..sort((a, b) => a.criadoEm.compareTo(b.criadoEm));

    var maxMatriculaInt = 0;
    for (final a in todosOrdenados) {
      if (a.matricula != null && a.matricula!.trim().isNotEmpty) {
        final parsed = int.tryParse(a.matricula!.replaceAll(RegExp(r'\D'), ''));
        if (parsed != null && parsed > maxMatriculaInt) {
          maxMatriculaInt = parsed;
        }
      }
    }

    var matriculasAtribuidas = 0;
    semMatricula.sort((a, b) => a.criadoEm.compareTo(b.criadoEm));

    var batch = _db.batch();
    var opsInBatch = 0;

    Future<void> flushBatch() async {
      if (opsInBatch == 0) return;
      final currentBatch = batch;
      await _retryPolicy.execute(currentBatch.commit);
      batch = _db.batch();
      opsInBatch = 0;
    }

    for (final aluno in semMatricula) {
      maxMatriculaInt++;
      final novaMatricula = maxMatriculaInt.toString().padLeft(4, '0');
      final rawSenha = (aluno.senha ?? '').trim().isEmpty
          ? novaMatricula
          : aluno.senha!.trim();
      final senhaHash = PasswordHasher.hashPortalPassword(
        tenantId: _tenantId,
        matricula: novaMatricula,
        senha: rawSenha,
      );

      final data = {
        'matricula': novaMatricula,
        'senhaHash': senhaHash,
        FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
      };

      batch.update(_alunosCol.doc(aluno.id), data);
      opsInBatch++;

      final updatedAluno = aluno.copyWith(
        matricula: novaMatricula,
        senhaHash: senhaHash,
      );
      _stagePortalProjection(batch, updatedAluno);
      opsInBatch++;

      matriculasAtribuidas++;

      if (opsInBatch >= _maxBatchOperations) {
        await flushBatch();
      }
    }

    await flushBatch();
    return matriculasAtribuidas;
  }

  /// Sincroniza em lote a projeção `portal_alunos` e `senhaHash` para alunos existentes.
  Future<int> backfillPortalProjections({required Iterable<Aluno> alunos}) {
    final running = _portalBackfillInFlight;
    if (running != null) return running;

    late final Future<int> future;
    future = _executarBackfillPortalProjections(alunos: alunos).whenComplete(
      () {
        if (identical(_portalBackfillInFlight, future)) {
          _portalBackfillInFlight = null;
        }
      },
    );
    _portalBackfillInFlight = future;
    return future;
  }

  Future<int> _executarBackfillPortalProjections({
    required Iterable<Aluno> alunos,
  }) async {
    var synced = 0;
    var batch = _db.batch();
    var opsInBatch = 0;

    Future<void> flushBatch() async {
      if (opsInBatch == 0) return;
      final currentBatch = batch;
      await _retryPolicy.execute(currentBatch.commit);
      batch = _db.batch();
      opsInBatch = 0;
    }

    for (final aluno in alunos) {
      final matricula = aluno.matricula?.trim() ?? '';
      if (matricula.isEmpty) continue;

      final rawSenha = (aluno.senha ?? '').trim().isEmpty
          ? matricula
          : aluno.senha!.trim();
      final expectedHash = PasswordHasher.isHashed(rawSenha)
          ? rawSenha
          : PasswordHasher.hashPortalPassword(
              tenantId: _tenantId,
              matricula: matricula,
              senha: rawSenha,
            );

      final updatedAluno = (aluno.senhaHash ?? '').trim() == expectedHash
          ? aluno
          : aluno.copyWith(senhaHash: expectedHash);

      if ((aluno.senhaHash ?? '').trim() != expectedHash) {
        batch.update(_alunosCol.doc(aluno.id), {
          'senhaHash': expectedHash,
          FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
        });
        opsInBatch++;
      }

      _stagePortalProjection(batch, updatedAluno);
      opsInBatch++;
      synced++;

      if (opsInBatch >= _maxBatchOperations) {
        await flushBatch();
      }
    }

    await flushBatch();
    return synced;
  }
}
