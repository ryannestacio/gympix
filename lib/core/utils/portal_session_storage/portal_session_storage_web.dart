import 'dart:convert';

import 'package:web/web.dart' as web;

const String _storageKey = 'gympix_portal_session_v1';

void savePortalSession({
  required String token,
  required String tenantId,
  required String matricula,
  required int savedAtEpochMs,
}) {
  try {
    final payload = jsonEncode({
      'token': token,
      'tenantId': tenantId,
      'matricula': matricula,
      'savedAt': savedAtEpochMs.toString(),
    });
    web.window.sessionStorage.setItem(_storageKey, payload);
  } catch (_) {}
}

Map<String, String>? loadPortalSession() {
  try {
    web.window.localStorage.removeItem(_storageKey);
    final raw = web.window.sessionStorage.getItem(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return {
        'token': (decoded['token'] ?? '').toString(),
        'tenantId': (decoded['tenantId'] ?? '').toString(),
        'matricula': (decoded['matricula'] ?? '').toString(),
        'savedAt': (decoded['savedAt'] ?? '').toString(),
      };
    }
  } catch (_) {}
  return null;
}

void clearPortalSession() {
  try {
    web.window.sessionStorage.removeItem(_storageKey);
  } catch (_) {}
}
