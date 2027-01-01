import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Utilitário de hash SHA-256 com salt para senhas do Portal do Aluno.
class PasswordHasher {
  PasswordHasher._();

  static const String prefix = 'sha256\$';

  static String normalizeMatriculaKey(String matricula) {
    return matricula.trim().toUpperCase().replaceAll('/', '_');
  }

  /// Gera hash determinístico com salt vinculado ao tenant e à matrícula.
  static String hashPortalPassword({
    required String tenantId,
    required String matricula,
    required String senha,
  }) {
    final cleanTenant = tenantId.trim();
    final cleanMatricula = normalizeMatriculaKey(matricula);
    final cleanSenha = senha.trim();
    final payload = utf8.encode(
      'gympix:portal:v1:$cleanTenant:$cleanMatricula:$cleanSenha',
    );
    final digest = sha256.convert(payload).toString();
    return '$prefix$digest';
  }

  static bool isHashed(String? value) {
    if (value == null) return false;
    return value.trim().startsWith(prefix);
  }

  /// Valida a senha informada contra `storedHash` (preferencial) ou fallback legado.
  static bool verifyPortalPassword({
    required String tenantId,
    required String matricula,
    required String candidateSenha,
    String? storedHash,
    String? legacyPlainSenha,
  }) {
    final candidate = candidateSenha.trim();
    if (candidate.isEmpty) return false;

    final expectedHash = hashPortalPassword(
      tenantId: tenantId,
      matricula: matricula,
      senha: candidate,
    );

    final cleanHash = storedHash?.trim() ?? '';
    if (cleanHash.isNotEmpty) {
      return _constantTimeEquals(cleanHash, expectedHash);
    }

    final legacy = (legacyPlainSenha ?? '').trim();
    final effectiveLegacy = legacy.isEmpty ? matricula.trim() : legacy;
    if (effectiveLegacy.isEmpty) return false;

    if (isHashed(effectiveLegacy)) {
      return _constantTimeEquals(effectiveLegacy, expectedHash);
    }
    return _constantTimeEquals(effectiveLegacy, candidate);
  }

  static bool _constantTimeEquals(String a, String b) {
    final aUnits = a.codeUnits;
    final bUnits = b.codeUnits;
    var diff = aUnits.length ^ bUnits.length;
    final len = aUnits.length < bUnits.length ? aUnits.length : bUnits.length;
    for (var i = 0; i < len; i++) {
      diff |= aUnits[i] ^ bUnits[i];
    }
    return diff == 0;
  }
}
