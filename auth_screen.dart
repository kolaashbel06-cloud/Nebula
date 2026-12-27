import 'package:flutter/material.dart';
import 'package:nebula/core/app_strings.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/core/validators.dart';
import 'package:nebula/services/auth_service.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _auth = AuthService();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _loading = false;
  bool _hidePassword = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final problem =
        Validators.email(_email.text) ?? Validators.password(_password.text);
    if (problem != null) {
      setState(() {
        _error = problem;
        _info = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      if (_signUp) {
        final res = await _auth.signUp(_email.text, _password.text);
        if (res.session == null && mounted) {
          setState(() => _info =
              'Compte créé ! Vérifie ta boîte mail pour confirmer ton adresse, '
              'puis connecte-toi.');
          _signUp = false;
        }
      } else {
        await _auth.signIn(_email.text, _password.text);
      }
      // En cas de succès, AuthGate affiche automatiquement le chat.
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Connexion impossible. Vérifie ton réseau.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final problem = Validators.email(_email.text);
    if (problem != null) {
      setState(() {
        _error = 'Entre ton e-mail ci-dessus pour recevoir le lien.';
        _info = null;
      });
      return;
    }
    try {
      await _auth.resetPassword(_email.text);
      if (!mounted) return;
      setState(() {
        _error = null;
        _info = "Si ce compte existe, un e-mail de réinitialisation vient d'être envoyé.";
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _google() async {
    setState(() {
      _error = null;
      _info = null;
    });
    try {
      final launched = await _auth.signInWithGoogle();
      if (!launched && mounted) {
        setState(() => _error = "Impossible d'ouvrir la connexion Google.");
      }
      // Au retour dans l'appli, AuthGate affiche automatiquement le chat.
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Connexion Google impossible. Vérifie que Google est activé dans Supabase.');
      }
    }
  }

  /// Carte « Se connecter avec Google » : l'emplacement de gauche accueille google_logo.png.
  Widget _googleCard(AppPalette p) {
    return Material(
      color: p.surface,
      shape: StadiumBorder(side: BorderSide(color: p.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: _google,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              const SizedBox(width: 24),
              SizedBox(
                width: 36,
                height: 36,
                child: Image.asset(
                  'assets/images/google_logo.png',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stack) =>
                      Icon(Icons.account_circle_outlined, color: p.muted),
                ),
              ),
              const SizedBox(width: 18),
              const Expanded(
                child: Center(
                  child: Text(
                    'Se connecter avec Google',
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 78),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: Image.asset('assets/icon/icon.png',
                          width: 96, height: 96),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Ulysse',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w300,
                        letterSpacing: 5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _signUp ? 'Crée ton compte' : AppStrings.tagline,
                      style: TextStyle(color: p.muted),
                    ),
                    const SizedBox(height: 28),
                    PillTextField(
                      controller: _email,
                      hint: 'Adresse e-mail',
                      icon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 12),
                    PillTextField(
                      controller: _password,
                      hint: 'Mot de passe',
                      icon: Icons.lock_outline_rounded,
                      obscure: _hidePassword,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      suffix: IconButton(
                        icon: Icon(_hidePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () =>
                            setState(() => _hidePassword = !_hidePassword),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.danger),
                      ),
                    ],
                    if (_info != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        _info!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.text),
                      ),
                    ],
                    const SizedBox(height: 22),
                    NebulaButton(
                      label: _signUp ? "S'inscrire" : 'Se connecter',
                      loading: _loading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(child: Divider(color: p.border)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text('ou', style: TextStyle(color: p.muted)),
                        ),
                        Expanded(child: Divider(color: p.border)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _googleCard(p),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => setState(() {
                                _signUp = !_signUp;
                                _error = null;
                                _info = null;
                              }),
                      child: Text(
                        _signUp
                            ? 'Déjà un compte ? Connecte-toi'
                            : 'Pas de compte ? Inscris-toi',
                      ),
                    ),
                    if (!_signUp)
                      TextButton(
                        onPressed: _loading ? null : _forgotPassword,
                        child: Text(
                          'Mot de passe oublié ?',
                          style: TextStyle(color: p.muted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
    );
  }
}
