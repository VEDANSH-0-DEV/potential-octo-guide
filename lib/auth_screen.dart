import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'csv_import.dart' show tenDigits;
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

  /// Sign in. If that fails and the email + mobile number are in an imported CSV that nobody
  /// has claimed yet, create their account with the mobile number as the password.
  Future<void> _signIn(String email, String pass) async {
    try {
      await sb.auth.signInWithPassword(email: email, password: pass);
      return;
    } on AuthException {
      // fall through to the imported-member checks below
    }
    final digits = tenDigits(pass);
    if (digits != null) {
      if (digits != pass) {
        try {
          await sb.auth.signInWithPassword(email: email, password: digits);
          return;
        } on AuthException {
          // keep going
        }
      }
      bool claimable = false;
      try {
        claimable = (await sb.rpc('can_claim', params: {'p_email': email, 'p_mobile': digits})) == true;
      } catch (_) {}
      if (claimable) {
        final r = await sb.auth.signUp(email: email, password: digits, data: {'needs_pw_change': true});
        if (r.session == null) {
          _say('We’ve sent a confirmation email. Open it, then sign in again.');
        }
        return;
      }
    }
    _say('That email and password don’t match. If you were added by the admin, your password is your 10-digit mobile number.', error: true);
  }

  Future<void> _submit() async {
    final email = _email.text.trim().toLowerCase(), pass = _pass.text;
    if (!email.contains('@')) return _say('Enter a valid email address.', error: true);
    if (pass.length < 6) return _say('Your password needs at least 6 characters.', error: true);
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      if (_signUp) {
        final r = await sb.auth.signUp(email: email, password: pass);
        if (r.session == null) _say('Account created. Open the confirmation email we sent, then sign in.');
      } else {
        await _signIn(email, pass);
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
                  Row(children: [
                    const AppLogo(size: 60),
                    const SizedBox(width: 14),
                    Text('Parivar Parichay', style: GoogleFonts.poppins(fontSize: 27, fontWeight: FontWeight.w700, color: soil)),
                  ]),
                  const SizedBox(height: 22),
                  Text(_signUp ? 'Create an account to add your profile and find other members.' : 'Sign in to see the members directory.',
                      style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 26),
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
                      helperText: _signUp ? null : 'Added by the admin? Your password is your 10-digit mobile number.',
                      helperMaxLines: 2,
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
