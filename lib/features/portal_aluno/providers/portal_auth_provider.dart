import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show FutureProvider;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/constants/firestore_paths.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/utils/password_hasher.dart';
import '../../../core/utils/portal_session_storage/portal_session_storage.dart';
import '../../alunos/models/aluno.dart';
import '../../alunos/repository/aluno_mapper.dart';
import '../../cobranca/services/pix_payload_service.dart';

part 'portal_auth_provider.g.dart';

class PortalAuthState {
  const PortalAuthState({
    this.aluno,
    this.isLoading = false,
    this.isRestoring = false,
    this.error,
  });

  final Aluno? aluno;
  final bool isLoading;
  final bool isRestoring;
  final String? error;

  PortalAuthState copyWith({
    Aluno? aluno,
    bool? isLoading,
    bool? isRestoring,
    String? error,
    bool clearAluno = false,
    bool clearError = false,
  }) {
    return PortalAuthState(
      aluno: clearAluno ? null : (aluno ?? this.aluno),
      isLoading: isLoading ?? this.isLoading,
      isRestoring: isRestoring ?? this.isRestoring,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

@riverpod
class PortalAuth extends _$PortalAuth {
  @override
  PortalAuthState build() {
    final saved = loadPortalSession();
    if (saved != null) {
      Future.microtask(() => _restoreSavedSession(saved));
      return const PortalAuthState(isRestoring: true);
    }
    return const PortalAuthState();
  }

  Future<void> _restoreSavedSession(StoredPortalSession saved) async {
    try {
      final firestore = ref.read(firestoreProvider);
      final aluno = await _fetchPortalAluno(
        firestore: firestore,
        tenantId: saved.tenantId,
        matricula: saved.matricula,
      );
      if (aluno == null || !aluno.ativo) {
        clearPortalSession();
        state = const PortalAuthState();
        return;
      }
      state = PortalAuthState(
        aluno: aluno.tenantId == null
            ? aluno.copyWith(tenantId: saved.tenantId)
            : aluno,
      );
    } catch (_) {
      state = const PortalAuthState();
    }
  }

  Future<Aluno?> _fetchPortalAluno({
    required FirebaseFirestore firestore,
    required String tenantId,
    required String matricula,
  }) async {
    final cleanTenant = tenantId.trim();
    final cleanMatricula = matricula.trim();
    final matriculaKey = PasswordHasher.normalizeMatriculaKey(cleanMatricula);

    // 1. Tenta projeção pública sanitizada O(1) (`portal_alunos/{matriculaKey}`).
    try {
      final portalDoc = await firestore
          .collection(FirestoreCollections.tenants)
          .doc(cleanTenant)
          .collection(FirestoreCollections.portalAlunos)
          .doc(matriculaKey)
          .get();
      if (portalDoc.exists) {
        return AlunoMapper.fromDoc(portalDoc);
      }
    } catch (_) {
      // Fallback abaixo para compatibilidade com fakes de teste ou base pré-migração.
    }

    // 2. Fallback compatível com coleção `alunos`.
    final query = await firestore
        .collection(FirestoreCollections.tenants)
        .doc(cleanTenant)
        .collection(FirestoreCollections.alunos)
        .where('matricula', isEqualTo: cleanMatricula)
        .limit(1)
        .get();

    if (query.docs.isEmpty) return null;
    return AlunoMapper.fromDoc(query.docs.first);
  }

  Future<bool> login(String matricula, String senha, String tenantId) async {
    state = state.copyWith(
      isLoading: true,
      isRestoring: false,
      clearError: true,
    );
    try {
      final firestore = ref.read(firestoreProvider);
      final cleanTenant = tenantId.trim();
      final cleanMatricula = matricula.trim();

      if (cleanTenant.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: 'Código da academia não informado.',
        );
        return false;
      }

      final found = await _fetchPortalAluno(
        firestore: firestore,
        tenantId: cleanTenant,
        matricula: cleanMatricula,
      );

      if (found == null) {
        state = state.copyWith(
          isLoading: false,
          error: 'Matrícula não cadastrada.',
        );
        return false;
      }

      if (!found.ativo) {
        state = state.copyWith(
          isLoading: false,
          error: 'Este aluno está inativo no sistema.',
        );
        return false;
      }

      final effectiveMatricula =
          (found.matricula ?? '').trim().isEmpty ? cleanMatricula : found.matricula!.trim();
      final passwordOk = PasswordHasher.verifyPortalPassword(
        tenantId: found.tenantId ?? cleanTenant,
        matricula: effectiveMatricula,
        candidateSenha: senha,
        storedHash: found.senhaHash,
        legacyPlainSenha: found.senha,
      );

      if (!passwordOk) {
        state = state.copyWith(
          isLoading: false,
          error: 'Senha incorreta.',
        );
        return false;
      }

      final resolvedAluno = found.tenantId == null
          ? found.copyWith(tenantId: cleanTenant)
          : found;

      savePortalSession(
        StoredPortalSession(
          tenantId: cleanTenant,
          matricula: effectiveMatricula,
          savedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      state = state.copyWith(isLoading: false, aluno: resolvedAluno);
      return true;
    } on FirebaseException catch (e) {
      final message = e.code == 'permission-denied'
          ? 'Matrícula não cadastrada ou portal ainda não sincronizado pela academia.'
          : 'Erro ao conectar: ${e.message ?? e.code}';
      state = state.copyWith(isLoading: false, error: message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Erro ao conectar: ${e.toString()}',
      );
      return false;
    }
  }

  void logout() {
    clearPortalSession();
    state = const PortalAuthState();
  }
}

final portalTenantMetadataProvider =
    FutureProvider.autoDispose<({String? nome, String? whatsapp})>((ref) async {
      final aluno = ref.watch(portalAuthProvider).aluno;
      final tenantId = aluno?.tenantId;
      if (tenantId == null || tenantId.trim().isEmpty) {
        return (nome: null, whatsapp: null);
      }
      try {
        final db = ref.watch(firestoreProvider);
        final doc = await FirestoreRefs.tenantDoc(db, tenantId.trim()).get();
        final data = doc.data();
        final nome = (data?['nome'] as String?)?.trim();
        final whatsapp = (data?['whatsappContato'] as String?)?.trim();
        return (
          nome: (nome != null && nome.isNotEmpty) ? nome : null,
          whatsapp: (whatsapp != null && whatsapp.isNotEmpty) ? whatsapp : null,
        );
      } catch (_) {
        return (nome: null, whatsapp: null);
      }
    });

@riverpod
Future<String?> portalPixPayload(Ref ref) async {
  final authState = ref.watch(portalAuthProvider);
  final aluno = authState.aluno;
  if (aluno == null || aluno.tenantId == null) return null;

  final referencia = DateTime.now();
  final referenciaStatus = Aluno.referenciaStatusDaCompetencia(referencia);
  final pagamento = aluno.pagamentoDoMes(referencia);
  final isPago = pagamento.status == PagamentoStatus.pago;
  final totalAberto = aluno.valorEmAbertoAte(
    referencia,
    referenciaStatus: referenciaStatus,
  );
  final valor = totalAberto > 0
      ? totalAberto
      : (isPago ? aluno.mensalidade : pagamento.valor);

  final db = ref.watch(firestoreProvider);
  final docRef = FirestoreRefs.tenantConfigDoc(
    db,
    aluno.tenantId!,
    FirestoreConfigDocs.pix,
  );
  final doc = await docRef.get();
  final data = doc.data();

  final pixKey = data?['pixCode'] as String?;
  if (pixKey == null || pixKey.trim().isEmpty) {
    throw StateError('Chave Pix da academia não cadastrada.');
  }

  final normalizedKey = pixKey.trim();

  const service = PixPayloadService();
  return service.resolvePayload(
    pixCodeOrKey: normalizedKey,
    amount: valor,
    merchantName: 'GYMPIX',
    merchantCity: 'BRASIL',
    txid: _buildPixTxid(aluno.id),
  );
}

String _buildPixTxid(String alunoId) {
  final normalized = alunoId.toUpperCase().replaceAll(
    RegExp(r'[^A-Z0-9]'),
    '',
  );
  if (normalized.isEmpty) return 'GYMPIX';
  final suffix = normalized.length <= 18
      ? normalized
      : normalized.substring(normalized.length - 18);
  return 'GYMPIX$suffix';
}
