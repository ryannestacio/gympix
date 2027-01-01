abstract final class PasswordHasher {
  static String normalizeMatriculaKey(String matricula) {
    return matricula.trim().toUpperCase().replaceAll('/', '_');
  }
}
