import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/screens/auth_screen.dart';
import 'package:nebula/screens/chat_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Aiguille vers la connexion ou le chat selon la session Supabase.
/// Sans configuration Supabase, on ouvre directement le chat (mode local).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.hasSupabase) return const ChatScreen();

    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.data?.session ?? auth.currentSession;
        if (session == null) return const AuthScreen();
        return ChatScreen(key: ValueKey(session.user.id));
      },
    );
  }
}
