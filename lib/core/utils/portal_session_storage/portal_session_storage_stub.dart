Map<String, String>? _memorySession;

void savePortalSession({
  required String token,
  required String tenantId,
  required String matricula,
  required int savedAtEpochMs,
}) {
  _memorySession = {
    'token': token,
    'tenantId': tenantId,
    'matricula': matricula,
    'savedAt': savedAtEpochMs.toString(),
  };
}

Map<String, String>? loadPortalSession() => _memorySession;

void clearPortalSession() {
  _memorySession = null;
}
