import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'admin_import.dart';
import 'admin_members.dart';
import 'csv_export.dart';
import 'main.dart' show sb;
import 'theme.dart';

typedef LogFn = Future<void> Function(String action, [String? target]);

/// The full admin panel: Overview, Members, Activity, Settings.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.adminName});
  final String adminName;
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  static const _cols = 'id,serial_no,title,first_name,second_name,surname,mob1,email,profession,org_name,'
      'res_city,res_state,photo_url,status,is_admin,created_at';
  late final TabController _tabs = TabController(length: 5, vsync: this);
  final _filterReq = ValueNotifier<String>('all');
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true, _failed = false;
  int _logTick = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _filterReq.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final all = <Map<String, dynamic>>[];
      for (var from = 0;; from += 1000) {
        final page = await sb.from('profiles').select(_cols).order('created_at', ascending: false).range(from, from + 999);
        all.addAll(List<Map<String, dynamic>>.from(page));
        if (page.length < 1000) break;
      }
      if (mounted) setState(() => _rows = all);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _log(String action, [String? target]) async {
    try {
      await sb.from('admin_log').insert({
        'admin_id': sb.auth.currentUser?.id,
        'admin_name': widget.adminName,
        'action': action,
        'target': target,
      });
      if (mounted) setState(() => _logTick++);
    } catch (_) {/* logging must never block an action */}
  }

  void _review(String filter) {
    _filterReq.value = filter;
    _tabs.animateTo(1);
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
              child: Row(children: [
                Text('Admin', style: Theme.of(context).textTheme.headlineMedium),
                const Spacer(),
                IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _load),
              ]),
            ),
            TabBar(
              controller: _tabs,
              labelColor: paddy,
              indicatorColor: turmeric,
              unselectedLabelColor: soil.withValues(alpha: .6),
              dividerColor: soil.withValues(alpha: .1),
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [Tab(text: 'Overview'), Tab(text: 'Members'), Tab(text: 'Import'), Tab(text: 'Activity'), Tab(text: 'Settings')],
            ),
            Expanded(
              child: _failed
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('Couldn’t load members.'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Try again')),
                      ]),
                    )
                  : _loading && _rows.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : TabBarView(controller: _tabs, children: [
                          _Overview(rows: _rows, onReview: _review),
                          MembersTab(rows: _rows, filterReq: _filterReq, refresh: () => setState(() {}), reload: _load, log: _log),
                          ImportTab(
                            existingEmails: _rows.map((r) => '${r['email'] ?? ''}'.toLowerCase()).where((e) => e.isNotEmpty).toSet(),
                            log: _log,
                          ),
                          _ActivityTab(key: ValueKey(_logTick)),
                          _SettingsTab(rows: _rows, log: _log),
                        ]),
            ),
          ]),
        ),
      );
}

// ---------------------------------------------------------------- Overview

class _Overview extends StatelessWidget {
  const _Overview({required this.rows, required this.onReview});
  final List<Map<String, dynamic>> rows;
  final void Function(String filter) onReview;

  @override
  Widget build(BuildContext context) {
    int n(bool Function(Map<String, dynamic>) t) => rows.where(t).length;
    final pending = n((r) => r['status'] == 'pending');
    final week = DateTime.now().subtract(const Duration(days: 7));
    final joined = n((r) => (DateTime.tryParse('${r['created_at']}') ?? DateTime(2000)).isAfter(week));

    final byState = <String, int>{};
    for (final r in rows) {
      final s = (r['res_state'] ?? '').toString().trim();
      if (s.isNotEmpty) byState[s] = (byState[s] ?? 0) + 1;
    }
    final top = (byState.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(6).toList();

    Widget tile(String label, int v, String filter) => InkWell(
          onTap: () => onReview(filter),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: soil.withValues(alpha: .08))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('$v', style: GoogleFonts.youngSerif(fontSize: 30, color: paddy)),
              Text(label, style: TextStyle(color: soil.withValues(alpha: .65))),
            ]),
          ),
        );

    return ListView(padding: const EdgeInsets.all(20), children: [
      if (pending > 0)
        InkWell(
          onTap: () => onReview('pending'),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: turmeric.withValues(alpha: .18), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.hourglass_top, color: soil),
              const SizedBox(width: 12),
              Expanded(child: Text('$pending ${pending == 1 ? 'member is' : 'members are'} waiting for approval', style: const TextStyle(fontWeight: FontWeight.w600))),
              const Text('Review', style: TextStyle(color: paddy, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.1,
        children: [
          tile('All members', rows.length, 'all'),
          tile('Waiting for approval', pending, 'pending'),
          tile('Approved', n((r) => r['status'] == 'approved'), 'approved'),
          tile('Rejected', n((r) => r['status'] == 'rejected'), 'rejected'),
          tile('Admins', n((r) => r['is_admin'] == true), 'admins'),
          tile('Joined in 7 days', joined, 'all'),
        ],
      ),
      const SizedBox(height: 26),
      Text('Where members live', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 10),
      if (top.isEmpty)
        Text('No residence states recorded yet.', style: TextStyle(color: soil.withValues(alpha: .6)))
      else
        for (final e in top)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 110, child: Text(e.key, overflow: TextOverflow.ellipsis)),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: e.value / top.first.value, minHeight: 10, color: paddy, backgroundColor: paddy.withValues(alpha: .1)),
                ),
              ),
              SizedBox(width: 40, child: Text('${e.value}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
          ),
    ]);
  }
}

// ---------------------------------------------------------------- Activity

class _ActivityTab extends StatefulWidget {
  const _ActivityTab({super.key});
  @override
  State<_ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<_ActivityTab> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await sb.from('admin_log').select().order('created_at', ascending: false).limit(150);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(r));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) return const Center(child: Text('Couldn’t load the activity log.\nHave you run supabase/admin_panel.sql?', textAlign: TextAlign.center));
    if (_rows.isEmpty) return const Center(child: Text('No admin actions yet.'));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        itemCount: _rows.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: soil.withValues(alpha: .08)),
        itemBuilder: (_, i) {
          final r = _rows[i];
          final when = DateFormat('d MMM, h:mm a').format(DateTime.parse(r['created_at']).toLocal());
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${r['action']}${r['target'] != null ? ': ${r['target']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${r['admin_name'] ?? 'An admin'}, $when'),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- Settings

class _SettingsTab extends StatefulWidget {
  const _SettingsTab({required this.rows, required this.log});
  final List<Map<String, dynamic>> rows;
  final LogFn log;
  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  bool? _require;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    try {
      final r = await sb.from('app_settings').select().eq('key', 'require_approval').maybeSingle();
      final v = r?['value'];
      if (mounted) setState(() => _require = !(v == false || v == 'false'));
    } catch (_) {
      if (mounted) setState(() => _require = true);
    }
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _toggle(bool on) async {
    final before = _require;
    setState(() => _require = on);
    try {
      await sb.from('app_settings').upsert({'key': 'require_approval', 'value': on});
      await widget.log(on ? 'Turned on approval for new members' : 'Turned off approval (new members join instantly)');
    } catch (_) {
      setState(() => _require = before);
      _toast('Couldn’t save the setting. Have you run supabase/admin_panel.sql?');
    }
  }

  Future<void> _export(String? status) async {
    setState(() => _exporting = true);
    try {
      _toast(await exportProfilesCsv(status: status));
    } catch (e) {
      _toast('Export failed: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admins = widget.rows.where((r) => r['is_admin'] == true).toList();
    Widget section(String t) => Padding(
          padding: const EdgeInsets.only(top: 26, bottom: 8),
          child: Text(t, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: paddy)),
        );
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('Joining', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: paddy)),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Approve new members before they get access'),
        subtitle: const Text('Turn off to let anyone who signs up see the directory straight away.'),
        value: _require ?? true,
        onChanged: _require == null ? null : _toggle,
      ),
      section('Data'),
      Wrap(spacing: 10, runSpacing: 10, children: [
        OutlinedButton.icon(onPressed: _exporting ? null : () => _export(null), icon: const Icon(Icons.download_outlined), label: const Text('Export everyone (CSV)')),
        OutlinedButton.icon(onPressed: _exporting ? null : () => _export('approved'), icon: const Icon(Icons.download_outlined), label: const Text('Export approved (CSV)')),
      ]),
      const SizedBox(height: 6),
      Text('Exports include date of birth and contact details. Keep the files private.', style: TextStyle(color: soil.withValues(alpha: .6), fontSize: 13)),
      section('Admins (${admins.length})'),
      for (final a in admins)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Avatar(url: a['photo_url'], name: '${a['first_name']} ${a['surname']}', radius: 20),
          title: Text(fullName(a)),
          subtitle: Text(a['email'] ?? a['mob1'] ?? ''),
        ),
      Text('Add or remove admins from Members, in a member’s menu.', style: TextStyle(color: soil.withValues(alpha: .6), fontSize: 13)),
      section('Account'),
      OutlinedButton(onPressed: () => sb.auth.signOut(), child: const Text('Sign out')),
    ]);
  }
}
