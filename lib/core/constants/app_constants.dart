class AppConstants {
  static const String appName = 'GymPix';
  // Habilitar o portal somente após a publicação e validação da função HTTP.
  static const bool portalMaintenance = bool.fromEnvironment(
    'PORTAL_MAINTENANCE',
    defaultValue: true,
  );
  static const String logoColor = 'web/icons/Icon-192.png';
  static const String logoDark = 'web/icons/Icon-dark-192.png';
}
