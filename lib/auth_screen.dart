import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'main.dart' show sb;
import 'theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _signUp = false, _busy = false, _hide = true;
  String? _msg;
  bool _isError = false;

  void _say(String m, {bool error = false}) => setState(() {
        _msg = m;
        _isError = error;
      });

  Future<void> _submit() async {
    final email = _email.text.trim(), pass = _pass.text;
    if (!email.contains('@')) return _say('Enter a valid email address.', error: true);
    if (pass.length < 6) return _say('Your password needs at least 6 characters.', error: true);
    setState(() => _busy = true);
    try {
      if (_signUp) {
        final r = await sb.auth.signUp(email: email, password: pass);
        if (r.session == null) _say('Account created. Open the confirmation email we sent, then sign in.');
      } else {
        await sb.auth.signInWithPassword(email: email, password: pass);
      }
    } on AuthException catch (e) {
      _say(e.message, error: true);
    } catch (_) {
      _say('Something went wrong. Check your connection and try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    try {
      await sb.auth.signInWithOAuth(OAuthProvider.google, redirectTo: kIsWeb ? null : AppConfig.mobileRedirect);
    } catch (_) {
      _say('Google sign-in didn’t start. Check that Google is enabled in Supabase.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 52,
                    height: 6,
                    decoration: BoxDecoration(color: turmeric, borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(height: 20),
                  Text('Dhartiputra', style: GoogleFonts.youngSerif(fontSize: 40, color: paddy)),
                  const SizedBox(height: 8),
                  Text(_signUp ? 'Create an account to add your profile and find other members.' : 'Sign in to see the members directory.',
                      style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass,
                    obscureText: _hide,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                  ),
                  if (_msg != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_msg!, style: TextStyle(color: _isError ? brick : paddy)),
                    ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_signUp ? 'Create account' : 'Sign in'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _google,
                      icon: const Icon(Icons.g_mobiledata, size: 30),
                      label: const Text('Continue with Google'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: () => setState(() {
                        _signUp = !_signUp;
                        _msg = null;
                      }),
                      child: Text(_signUp ? 'Already a member? Sign in' : 'New here? Create an account'),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
