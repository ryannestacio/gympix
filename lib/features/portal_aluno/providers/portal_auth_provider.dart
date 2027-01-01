import 'dart:async';
import 'portal_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show FutureProvider;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/constants/firestore_paths.dart';
import '../../../core/providers/firebase_providers.dart';

import '../../../core/utils/portal_session_storage/portal_session_storage.dart';
import '../../alunos/models/aluno.dart';
import '../../alunos/repository/aluno_mapper.dart';
import '../../cobranca/services/pix_payload_service.dart';

part 'portal_auth_provider.g.dart';

class PortalAuthState {
  const PortalAuthState({
    this.aluno,
    this.pixCode,
    this.isLoading = false,
    this.isRestoring = false,
    this.error,
  });

  final Aluno? aluno;
  final String? pixCode;
  final bool isLoading;
  final bool isRestoring;
  final String? error;
}

@riverpod
class PortalAuth extends _$PortalAuth {
  Timer? _expiry;
  int _attempt = 0;
  @override
  PortalAuthState build() {
    ref.onDispose(() => _expiry?.cancel());
    final saved = loadPortalSession();
    if (saved != null) {
      final attempt = ++_attempt;
      scheduleMicrotask(() {
        if (ref.mounted && _attempt == attempt) {
          unawaited(_open(_sessionRequest(saved, 'restore'), attempt));
        }
      });
      return const PortalAuthState(isRestoring: true);
    }
    return const PortalAuthState();
  }

  Map<String, String> _sessionRequest(
    StoredPortalSession saved,
    String action,
  ) => {
    'action': action,
    'matricula': saved.matricula,
    'tenantId': saved.tenantId,
    'token': saved.token,
  };

  Future<bool> login(
    String matricula,
    String senha,
    String tenantId, {
    String? code,
  }) {
    _expiry?.cancel();
    clearPortalSession();
    state = const PortalAuthState(isLoading: true);
    return _open({
      'action': code == null ? 'login' : 'activate',
      'matricula': matricula.trim(),
      'senha': senha,
      'tenantId': tenantId.trim(),
      if (code != null) 'code': code.trim(),
    }, ++_attempt);
  }

  Future<bool> _open(Map<String, String> body, int attempt) async {
    try {
      final result = await ref.read(portalApiProvider).request(body);
      if (!ref.mounted || attempt != _attempt) return false;
      if (result == null) {
        clearPortalSession();
        state = const PortalAuthState(
          error:
              'Acesso inválido ou expirado. Verifique os dados ou solicite um novo código à academia. Após 5 tentativas, aguarde 15 minutos.',
        );
        return false;
      }
      final data = result['aluno'] as Map<String, dynamic>;
      final aluno = AlunoMapper.fromData(data, id: data['alunoId'] as String);
      final remaining = DateTime.fromMillisecondsSinceEpoch(
        result['expiresAt'] as int,
      ).difference(DateTime.now());
      final token = result['token'] as String;
      if (remaining <= Duration.zero ||
          token.isEmpty ||
          !aluno.ativo ||
          aluno.tenantId != body['tenantId'] ||
          aluno.matricula?.toUpperCase() != body['matricula']!.toUpperCase()) {
        throw const FormatException();
      }
      savePortalSession(
        StoredPortalSession(
          token: token,
          tenantId: aluno.tenantId!,
          matricula: aluno.matricula!,
          savedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      _expiry = Timer(remaining, logout);
      state = PortalAuthState(
        aluno: aluno,
        pixCode: result['pixCode'] as String?,
      );
      return true;
    } catch (_) {
      if (ref.mounted && attempt == _attempt) {
        state = const PortalAuthState(
          error: 'Não foi possível conectar ao portal. Tente novamente.',
        );
      }
      return false;
    }
  }

  void logout() {
    _attempt++;
    _expiry?.cancel();
    final saved = loadPortalSession();
    clearPortalSession();
    if (saved != null) {
      ref
          .read(portalApiProvider)
          .request(_sessionRequest(saved, 'logout'))
          .ignore();
    }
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

  final pixKey = authState.pixCode;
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
  final normalized = alunoId.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (normalized.isEmpty) return 'GYMPIX';
  final suffix = normalized.length <= 18
      ? normalized
      : normalized.substring(normalized.length - 18);
  return 'GYMPIX$suffix';
}
