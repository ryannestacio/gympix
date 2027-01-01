Map<String, String>? _memorySession;

void savePortalSession({
  required String tenantId,
  required String matricula,
  required int savedAtEpochMs,
}) {
  _memorySession = {
    'tenantId': tenantId,
    'matricula': matricula,
    'savedAt': savedAtEpochMs.toString(),
  };
}

Map<String, String>? loadPortalSession() => _memorySession;

void clearPortalSession() {
  _memorySession = null;
}
