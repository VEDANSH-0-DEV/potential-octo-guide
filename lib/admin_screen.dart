import 'package:flutter/material.dart';

import 'csv_export.dart';
import 'main.dart' show sb;
import 'profile_view.dart';
import 'theme.dart';
import 'wizard.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  static const _cols = 'id,serial_no,title,first_name,second_name,surname,mob1,email,res_city,res_state,photo_url,status,created_at';
  List<Map<String, dynamic>> _rows = [];
  String _filter = 'pending';
  bool _loading = true, _failed = false, _exporting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final r = await sb.from('profiles').select(_cols).order('created_at', ascending: false).limit(1000);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(r));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _setStatus(Map<String, dynamic> m, String status) async {
    try {
      await sb.from('profiles').update({'status': status}).eq('id', m['id']);
      setState(() => m['status'] = status);
      _toast('${m['first_name']} ${status == 'approved' ? 'approved' : 'moved to rejected'}.');
    } catch (_) {
      _toast('Couldn’t update ${m['first_name']}. Check your connection and try again.');
    }
  }

  Future<void> _edit(Map<String, dynamic> m) async {
    try {
      final full = await sb.from('profiles').select().eq('id', m['id']).single();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ProfileWizard(initial: full, targetId: m['id'], onSaved: _load),
      ));
    } catch (_) {
      _toast('Couldn’t open this profile. Try again.');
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

  int _count(String s) => _rows.where((r) => r['status'] == s).length;

  @override
  Widget build(BuildContext context) {
    final shown = _rows.where((r) => r['status'] == _filter).toList();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
            child: Row(children: [
              Text('Admin', style: Theme.of(context).textTheme.headlineMedium),
              const Spacer(),
              if (_exporting)
                const Padding(padding: EdgeInsets.all(12), child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              else
                PopupMenuButton<String?>(
                  tooltip: 'Export CSV',
                  icon: const Icon(Icons.download_outlined),
                  onSelected: (v) => _export(v == 'all' ? null : v),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'approved', child: Text('Export approved members (CSV)')),
                    PopupMenuItem(value: 'all', child: Text('Export everyone (CSV)')),
                  ],
                ),
              IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _load),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Wrap(spacing: 8, children: [
              for (final s in const ['pending', 'approved', 'rejected'])
                ChoiceChip(
                  label: Text('${s[0].toUpperCase()}${s.substring(1)} (${_count(s)})'),
                  selected: _filter == s,
                  selectedColor: paddy.withValues(alpha: .16),
                  onSelected: (_) => setState(() => _filter = s),
                ),
            ]),
          ),
          Expanded(child: _body(shown)),
        ]),
      ),
    );
  }

  Widget _body(List<Map<String, dynamic>> shown) {
    if (_loading && _rows.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Couldn’t load members.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Try again')),
        ]),
      );
    }
    if (shown.isEmpty) {
      return Center(child: Text(_filter == 'pending' ? 'No one is waiting for approval.' : 'No $_filter members.'));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        itemCount: shown.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: soil.withValues(alpha: .08)),
        itemBuilder: (_, i) {
          final m = shown[i];
          final place = [m['res_city'], m['res_state']].where((e) => e != null && '$e'.isNotEmpty).join(', ');
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => Scaffold(appBar: AppBar(), body: SafeArea(child: ProfileView(id: m['id']))),
                )),
                child: Row(children: [
                  Avatar(url: m['photo_url'], name: '${m['first_name']} ${m['surname']}', radius: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(fullName(m), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                      Text([m['mob1'], place].where((e) => e != null && '$e'.isNotEmpty).join('  |  '),
                          style: TextStyle(color: soil.withValues(alpha: .65))),
                    ]),
                  ),
                  Text('#${m['serial_no']}', style: TextStyle(color: soil.withValues(alpha: .45))),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                TextButton(onPressed: () => _edit(m), child: const Text('Edit details')),
                const SizedBox(width: 4),
                if (m['status'] != 'approved')
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => _setStatus(m, 'approved'),
                    child: const Text('Approve'),
                  ),
                if (m['status'] != 'approved' && m['status'] != 'rejected') const SizedBox(width: 8),
                if (m['status'] != 'rejected')
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), foregroundColor: brick),
                    onPressed: () => _setStatus(m, 'rejected'),
                    child: Text(m['status'] == 'approved' ? 'Remove access' : 'Reject'),
                  ),
              ]),
            ]),
          );
        },
      ),
    );
  }
}
