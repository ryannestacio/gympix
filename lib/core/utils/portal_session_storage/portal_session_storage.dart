import 'portal_session_storage_stub.dart'
    if (dart.library.js_interop) 'portal_session_storage_web.dart'
    as impl;

class StoredPortalSession {
  const StoredPortalSession({
    required this.token,
    required this.tenantId,
    required this.matricula,
    required this.savedAtEpochMs,
  });

  final String token;
  final String tenantId;
  final String matricula;
  final int savedAtEpochMs;

  bool isExpired({Duration maxAge = const Duration(hours: 1)}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return (now - savedAtEpochMs) > maxAge.inMilliseconds;
  }
}

void savePortalSession(StoredPortalSession session) {
  impl.savePortalSession(
    token: session.token,
    tenantId: session.tenantId,
    matricula: session.matricula,
    savedAtEpochMs: session.savedAtEpochMs,
  );
}

StoredPortalSession? loadPortalSession() {
  final map = impl.loadPortalSession();
  if (map == null) return null;
  final token = map['token'] ?? '';
  if (token.isEmpty) return null;
  final tenantId = map['tenantId']?.trim() ?? '';
  final matricula = map['matricula']?.trim() ?? '';
  final savedAt = int.tryParse(map['savedAt'] ?? '') ?? 0;
  if (tenantId.isEmpty || matricula.isEmpty || savedAt <= 0) return null;
  final session = StoredPortalSession(
    token: token,
    tenantId: tenantId,
    matricula: matricula,
    savedAtEpochMs: savedAt,
  );
  if (session.isExpired()) {
    clearPortalSession();
    return null;
  }
  return session;
}

void clearPortalSession() {
  impl.clearPortalSession();
}
