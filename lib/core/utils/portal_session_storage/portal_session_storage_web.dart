import 'dart:convert';

import 'package:web/web.dart' as web;

const String _storageKey = 'gympix_portal_session_v1';

void savePortalSession({
  required String tenantId,
  required String matricula,
  required int savedAtEpochMs,
}) {
  try {
    final payload = jsonEncode({
      'tenantId': tenantId,
      'matricula': matricula,
      'savedAt': savedAtEpochMs.toString(),
    });
    web.window.localStorage.setItem(_storageKey, payload);
  } catch (_) {}
}

Map<String, String>? loadPortalSession() {
  try {
    final raw = web.window.localStorage.getItem(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return {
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
    web.window.localStorage.removeItem(_storageKey);
  } catch (_) {}
}
