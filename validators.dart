/// Validations simples pour les formulaires.
class Validators {
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? email(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'Entre ton adresse e-mail.';
    if (!_email.hasMatch(v)) return "Cette adresse e-mail n'a pas l'air valide.";
    return null;
  }

  static String? password(String value) {
    if (value.isEmpty) return 'Entre ton mot de passe.';
    if (value.length < 6) {
      return 'Le mot de passe doit contenir au moins 6 caractères.';
    }
    return null;
  }
}
