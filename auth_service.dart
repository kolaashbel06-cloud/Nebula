import 'package:supabase_flutter/supabase_flutter.dart';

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

  Future<void> signOut() => _auth.signOut();
}
