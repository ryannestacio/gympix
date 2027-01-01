import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/firestore_fields.dart';
import '../../../core/utils/password_hasher.dart';
import '../models/aluno.dart';

/// Converte [Aluno] e [PagamentoMensal] para/de documentos do Firestore.
/// Toda a logica de mapeamento de persistencia fica aqui,
/// mantendo os models de dominio livres de dependencia de banco.
class AlunoMapper {
  // --- Aluno: Firestore ---

  /// Converte um [Aluno] em mapa para criação no Firestore.
  static Map<String, Object?> toFirestoreCreate(Aluno aluno) {
    final nowTimestamp = FieldValue.serverTimestamp();
    return {
      ...toFirestoreUpdate(aluno),
      FirestoreFields.createdAt: nowTimestamp,
      FirestoreFields.updatedAt: nowTimestamp,
      'criadoEm': FieldValue.serverTimestamp(),
      FirestoreFields.ativo: aluno.ativo,
      FirestoreFields.status: aluno.ativo
          ? FirestoreStatus.ativo
          : FirestoreStatus.arquivado,
      'arquivadoEm': aluno.arquivadoEm == null
          ? null
          : Timestamp.fromDate(aluno.arquivadoEm!),
      'pagamentos': {
        for (final entry in aluno.pagamentos.entries)
          entry.key: _pagamentoToMap(entry.value),
      },
    };
  }

  /// Converte os campos editaveis de um [Aluno] em mapa para update.
  static Map<String, Object?> toFirestoreUpdate(Aluno aluno) {
    final map = <String, Object?>{
      'nome': aluno.nome,
      'telefone': aluno.telefone,
      'observacao': aluno.observacao,
      'diaVencimento': aluno.diaVencimento,
      'mensalidade': aluno.mensalidade,
      'matricula': aluno.matricula,
      'senha': aluno.senha,
      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };
    if (aluno.senhaHash != null && aluno.senhaHash!.trim().isNotEmpty) {
      map['senhaHash'] = aluno.senhaHash!.trim();
    }
    return map;
  }

  /// Projeção pública sanitizada para `tenants/{tenantId}/portal_alunos/{matricula}`.
  /// Omite deliberadamente `telefone`, `observacao` e `senha` em texto puro.
  static Map<String, Object?>? toPortalFirestore(
    Aluno aluno, {
    required String tenantId,
  }) {
    final matricula = aluno.matricula?.trim() ?? '';
    if (matricula.isEmpty) return null;

    final rawSenha = (aluno.senha ?? '').trim().isEmpty
        ? matricula
        : aluno.senha!.trim();
    final senhaHash = (aluno.senhaHash ?? '').trim().isNotEmpty
        ? aluno.senhaHash!.trim()
        : (PasswordHasher.isHashed(rawSenha)
              ? rawSenha
              : PasswordHasher.hashPortalPassword(
                  tenantId: tenantId,
                  matricula: matricula,
                  senha: rawSenha,
                ));

    return {
      'alunoId': aluno.id,
      FirestoreFields.tenantId: tenantId,
      FirestoreFields.docType: FirestoreDocTypes.portalAluno,
      'nome': aluno.nome,
      'matricula': matricula,
      'senhaHash': senhaHash,
      'diaVencimento': aluno.diaVencimento,
      'mensalidade': aluno.mensalidade,
      FirestoreFields.ativo: aluno.ativo,
      FirestoreFields.status: aluno.ativo
          ? FirestoreStatus.ativo
          : FirestoreStatus.arquivado,
      'criadoEm': Timestamp.fromDate(aluno.criadoEm),
      'arquivadoEm': aluno.arquivadoEm == null
          ? null
          : Timestamp.fromDate(aluno.arquivadoEm!),
      'pagamentos': {
        for (final entry in aluno.pagamentos.entries)
          entry.key: _pagamentoPortalToMap(entry.value),
      },
      FirestoreFields.updatedAt: FieldValue.serverTimestamp(),
    };
  }

  static Aluno fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final createdAtRaw = data[FirestoreFields.createdAt];
    final criado = createdAtRaw ?? data['criadoEm'];
    final arquivado = data['arquivadoEm'];
    final diaVencimento = _parseDia(data['diaVencimento'], 1);
    final mensalidade = _parseDouble(data['mensalidade'], 0);
    final status = data[FirestoreFields.status];
    final matriculaRaw = data['matricula'];
    final matricula = matriculaRaw is String ? matriculaRaw.trim() : null;
    final senhaRaw = data['senha'];
    final senha = senhaRaw is String ? senhaRaw : null;
    final senhaHashRaw = data['senhaHash'];
    final senhaHash = senhaHashRaw is String ? senhaHashRaw.trim() : null;
    final tenantIdRaw = data[FirestoreFields.tenantId];
    final tenantId = tenantIdRaw is String ? tenantIdRaw : null;
    final resolvedId = (data['alunoId'] is String &&
            (data['alunoId'] as String).trim().isNotEmpty)
        ? (data['alunoId'] as String).trim()
        : doc.id;

    final pagamentos = <String, PagamentoMensal>{};
    final rawPagamentos = data['pagamentos'];
    if (rawPagamentos is Map) {
      for (final entry in rawPagamentos.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (value is Map<String, dynamic>) {
          pagamentos[key] = _pagamentoFromMap(
            key,
            value,
            fallbackValor: mensalidade,
            fallbackDiaVencimento: diaVencimento,
          );
        } else if (value is Map) {
          pagamentos[key] = _pagamentoFromMap(
            key,
            Map<String, dynamic>.from(value),
            fallbackValor: mensalidade,
            fallbackDiaVencimento: diaVencimento,
          );
        }
      }
    }

    final ativoFromFlag = data[FirestoreFields.ativo];
    final ativoFromStatus = _statusToAtivo(status);
    return Aluno(
      id: resolvedId,
      nome: (data['nome'] ?? '') as String,
      telefone: (data['telefone'] ?? '') as String,
      observacao: ((data['observacao'] ?? '') as String).trim(),
      diaVencimento: diaVencimento,
      mensalidade: mensalidade,
      criadoEm: (criado is Timestamp) ? criado.toDate() : DateTime.now(),
      pagamentos: pagamentos,
      ativo: ativoFromFlag is bool ? ativoFromFlag : (ativoFromStatus ?? true),
      arquivadoEm: arquivado is Timestamp ? arquivado.toDate() : null,
      pagoLegado: data['pago'] as bool?,
      matricula: matricula,
      senha: senha,
      senhaHash: senhaHash,
      tenantId: tenantId,
      hasPendingWrites: doc.metadata.hasPendingWrites,
    );
  }

  // --- PagamentoMensal: mapas internos ---

  /// Converte [PagamentoMensal] em mapa para Firestore.
  static Map<String, Object?> pagamentoToFirestore(PagamentoMensal p) {
    return _pagamentoToMap(p);
  }

  static Map<String, Object?> _pagamentoPortalToMap(PagamentoMensal p) {
    return {
      'competencia': p.competencia,
      'valor': p.valor,
      'status': p.status.name,
      'diaVencimento': p.diaVencimento,
      'pagoEm': p.pagoEm == null ? null : Timestamp.fromDate(p.pagoEm!),
    };
  }

  static Map<String, Object?> _pagamentoToMap(PagamentoMensal p) {
    return {
      'competencia': p.competencia,
      'valor': p.valor,
      'status': p.status.name,
      'diaVencimento': p.diaVencimento,
      'pagoEm': p.pagoEm == null ? null : Timestamp.fromDate(p.pagoEm!),
      'comprovanteUrl': p.comprovanteUrl,
      'observacao': p.observacao,
    };
  }

  static PagamentoMensal _pagamentoFromMap(
    String competencia,
    Map<String, dynamic> map, {
    required double fallbackValor,
    required int fallbackDiaVencimento,
  }) {
    final rawPagoEm = map['pagoEm'];
    return PagamentoMensal(
      competencia: competencia,
      valor: _parseDouble(map['valor'], fallbackValor),
      status: _parseStatus(map['status'], fallbackDiaVencimento),
      diaVencimento: _parseDia(map['diaVencimento'], fallbackDiaVencimento),
      pagoEm: rawPagoEm is Timestamp ? rawPagoEm.toDate() : null,
      comprovanteUrl: (map['comprovanteUrl'] as String?)?.trim(),
      observacao: (map['observacao'] as String?)?.trim(),
    );
  }

  // --- Helpers ---

  static int _parseDia(dynamic value, int fallback) {
    if (value is int) {
      return value.clamp(1, 31).toInt();
    }
    if (value is num) {
      return value.toInt().clamp(1, 31);
    }
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed.clamp(1, 31).toInt();
    }
    return fallback;
  }

  static double _parseDouble(dynamic value, double fallback) {
    if (value is num) return value.toDouble();
    if (value is String) {
      final normalized = value.replaceAll(',', '.').trim();
      final parsed = double.tryParse(normalized);
      if (parsed != null) return parsed;
    }
    return fallback;
  }

  static PagamentoStatus _parseStatus(dynamic value, int diaVencimento) {
    if (value is String) {
      for (final status in PagamentoStatus.values) {
        if (status.name == value) return status;
      }
    }
    return _isVencimentoEmAtraso(DateTime.now(), diaVencimento)
        ? PagamentoStatus.atrasado
        : PagamentoStatus.pendente;
  }

  static bool? _statusToAtivo(dynamic value) {
    if (value is! String) return null;
    final normalized = value.trim().toLowerCase();
    if (normalized == FirestoreStatus.ativo) return true;
    if (normalized == FirestoreStatus.arquivado ||
        normalized == FirestoreStatus.inativo) {
      return false;
    }
    return null;
  }

  static bool _isVencimentoEmAtraso(DateTime referenceDate, int diaVencimento) {
    final hoje = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final vencimento = Aluno.dataVencimento(diaVencimento, referenceDate);
    return hoje.isAfter(vencimento);
  }
}
