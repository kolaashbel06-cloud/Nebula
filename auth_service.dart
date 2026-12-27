import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Authentification par e-mail / mot de passe via Supabase.
class AuthService {
  GoTrueClient get _auth => Supabase.instance.client.auth;

  User? get currentUser => _auth.currentUser;

  Future<AuthResponse> signIn(String email, String password) {
    return _auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<AuthResponse> signUp(String email, String password) {
    return _auth.signUp(email: email.trim(), password: password);
  }

  Future<void> resetPassword(String email) {
    return _auth.resetPasswordForEmail(email.trim());
  }

  /// Connexion avec Google : ouvre le navigateur, puis revient dans l'appli
  /// par le lien com.nebula.nebula://login-callback.
  Future<bool> signInWithGoogle() {
    return _auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'com.nebula.nebula://login-callback',
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  Future<void> signOut() => _auth.signOut();
}
