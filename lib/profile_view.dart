import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;
import 'package:supabase_flutter/supabase_flutter.dart' show UserAttributes;
import 'package:url_launcher/url_launcher.dart';

import 'main.dart' show sb;
import 'theme.dart';
import 'wizard.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key, required this.id, this.isMe = false, this.onChanged});
  final String id;
  final bool isMe;
  final VoidCallback? onChanged;
  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  late Future<Map<String, dynamic>> _f = _load();
  Future<Map<String, dynamic>> _load() => sb.from('profiles').select().eq('id', widget.id).single();

  Future<void> _open(String scheme, String value) =>
      launchUrl(Uri(scheme: scheme, path: value.replaceAll(' ', '')));

  Future<void> _changePassword() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Choose a new password'),
        content: TextField(controller: c, obscureText: true, decoration: const InputDecoration(labelText: 'New password (8+ characters)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    final pw = c.text;
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (pw.length < 8) {
      messenger.showSnackBar(const SnackBar(content: Text('Use at least 8 characters.')));
      return;
    }
    try {
      await sb.auth.updateUser(UserAttributes(password: pw, data: {'needs_pw_change': false}));
      messenger.showSnackBar(const SnackBar(content: Text('Password changed.')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Couldn’t change the password. Try again.')));
    }
    if (mounted) setState(() {});
  }

  Future<void> _edit(Map<String, dynamic> p) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ProfileWizard(
        initial: p,
        onSaved: () {
          setState(() => _f = _load());
          widget.onChanged?.call();
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError || snap.data == null) return const Center(child: Text('Couldn’t load this profile.'));
          final p = snap.data!;
          final age = ageOf(p['dob']);
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(padding: const EdgeInsets.all(24), children: [
                Center(child: Avatar(url: p['photo_url'], name: '${p['first_name']} ${p['surname']}', radius: 56)),
                const SizedBox(height: 14),
                Text(fullName(p), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 4),
                Text(
                  [
                    if (age != null) '$age years',
                    'Member #${p['serial_no']}',
                  ].join(', '),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: soil.withValues(alpha: .6)),
                ),
                const SizedBox(height: 16),
                if (widget.isMe && sb.auth.currentUser?.userMetadata?['needs_pw_change'] == true)
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: turmeric.withValues(alpha: .18), borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Expanded(child: Text('Your password is still your mobile number. Choose your own to keep your account safe.')),
                      TextButton(onPressed: _changePassword, child: const Text('Change')),
                    ]),
                  ),
                if (widget.isMe)
                  Row(children: [
                    Expanded(child: FilledButton(onPressed: () => _edit(p), child: const Text('Edit profile'))),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => sb.auth.signOut(),
                      child: const Text('Sign out'),
                    ),
                  ]),
                if (widget.isMe)
                  Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _changePassword, child: const Text('Change password'))),
                _section('Reach them', [
                  _tap('Mobile', p['mob1'], () => _open('tel', p['mob1'])),
                  _tap('Mobile 2', p['mob2'], () => _open('tel', p['mob2'] ?? '')),
                  _tap('Email', p['email'], () => _open('mailto', p['email'] ?? '')),
                  _tap('Email 2', p['email2'], () => _open('mailto', p['email2'] ?? '')),
                  _row('Phone (office)', p['tel_off']),
                  _row('Phone (home)', p['tel_res']),
                ]),
                _section('Work', [
                  _row('Profession', p['profession']),
                  _row('Designation', p['designation']),
                  _row('Organisation', p['org_name']),
                  _row('Ministry', p['ministry']),
                ]),
                _section('Addresses', [
                  _row('Office', _addr(p, 'off', pin: true)),
                  _row('Residence', _addr(p, 'res', pin: true)),
                  _row('Permanent', _addr(p, 'perm')),
                ]),
                _section('Family', [
                  _row('Father', p['father_name']),
                  if (p['spouse'] is Map)
                    _row('Spouse', [
                      p['spouse']['name'],
                      p['spouse']['profession'],
                      p['spouse']['mobile'],
                    ].where((e) => e != null && '$e'.isNotEmpty).join(', ')),
                  for (final k in (p['children'] as List? ?? []))
                    _row('Child', '${k['name']}${'${k['age']}'.isNotEmpty ? ', ${k['age']}' : ''}'),
                ]),
              ]),
            ),
          );
        },
      );

  String _addr(Map<String, dynamic> p, String k, {bool pin = false}) => [
        p['${k}_address'],
        p['${k}_city'],
        p['${k}_state'],
        if (pin) p['${k}_pin'],
      ].where((e) => e != null && '$e'.trim().isNotEmpty).join(', ');

  Widget _section(String title, List<Widget> rows) {
    final visible = rows.where((w) => w is! SizedBox).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: GoogleFonts.youngSerif(fontSize: 18, color: paddy)),
        const SizedBox(height: 4),
        Divider(color: turmeric, thickness: 2, endIndent: 260),
        ...visible,
      ]),
    );
  }

  Widget _row(String label, dynamic value) {
    final s = value?.toString().trim() ?? '';
    if (s.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 112, child: Text(label, style: TextStyle(color: soil.withValues(alpha: .6)))),
        Expanded(child: SelectableText(s, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5))),
      ]),
    );
  }

  Widget _tap(String label, dynamic value, VoidCallback onTap) {
    final s = value?.toString().trim() ?? '';
    if (s.isEmpty) return const SizedBox.shrink();
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 112, child: Text(label, style: TextStyle(color: soil.withValues(alpha: .6)))),
          Expanded(child: Text(s, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5, color: paddy, decoration: TextDecoration.underline))),
        ]),
      ),
    );
  }
}
