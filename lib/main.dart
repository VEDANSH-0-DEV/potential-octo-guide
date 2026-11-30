import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_screen.dart';
import 'auth_screen.dart';
import 'config.dart';
import 'directory.dart';
import 'news_screen.dart';
import 'pending_screen.dart';
import 'profile_view.dart';
import 'theme.dart';
import 'wizard.dart';

final sb = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: AppConfig.url, anonKey: AppConfig.anonKey);
  runApp(const ParivarParichayApp());
}

class ParivarParichayApp extends StatelessWidget {
  const ParivarParichayApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Parivar Parichay',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const Gate(),
      );
}

/// Signed out -> sign-in. Signed in without a profile -> wizard. Otherwise the app.
class Gate extends StatelessWidget {
  const Gate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
        stream: sb.auth.onAuthStateChange,
        builder: (_, __) {
          final user = sb.auth.currentUser;
          if (user == null) return const AuthScreen();
          return ProfileGate(key: ValueKey(user.id), uid: user.id);
        },
      );
}

class ProfileGate extends StatefulWidget {
  const ProfileGate({super.key, required this.uid});
  final String uid;
  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  late Future<Map<String, dynamic>?> _me = _load();

  Future<Map<String, dynamic>?> _load() async {
    var p = await sb.from('profiles').select().eq('id', widget.uid).maybeSingle();
    if (p == null) {
      // Someone from an imported CSV signing in for the first time gets their profile created here.
      try {
        final claimed = await sb.rpc('claim_import');
        if (claimed == true) p = await sb.from('profiles').select().eq('id', widget.uid).maybeSingle();
      } catch (_) {/* not an imported member: they'll fill in the wizard */}
    }
    return p;
  }

  void _reload() => setState(() => _me = _load());

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
        future: _me,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('We couldn’t load your profile.\nCheck your connection and try again.', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _reload, child: const Text('Try again')),
                  ]),
                ),
              ),
            );
          }
          final me = snap.data;
          if (me == null) return ProfileWizard(onSaved: _reload);
          if (me['status'] != 'approved') return PendingScreen(me: me, onChanged: _reload);
          return HomeShell(me: me, onChanged: _reload);
        },
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.me, required this.onChanged});
  final Map<String, dynamic> me;
  final VoidCallback onChanged;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool get _isAdmin => widget.me['is_admin'] == true;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: IndexedStack(index: _tab, children: [
            const DirectoryScreen(),
            NewsScreen(isAdmin: _isAdmin, authorName: fullName(widget.me)),
            ProfileView(id: widget.me['id'], isMe: true, onChanged: widget.onChanged),
            if (_isAdmin) AdminScreen(adminName: fullName(widget.me)),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Members'),
            NavigationDestination(icon: Icon(Icons.campaign_outlined), selectedIcon: Icon(Icons.campaign), label: 'News'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'My profile'),
            if (_isAdmin)
              NavigationDestination(icon: Icon(Icons.admin_panel_settings_outlined), selectedIcon: Icon(Icons.admin_panel_settings), label: 'Admin'),
          ],
        ),
      );
}
