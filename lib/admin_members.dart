import 'package:flutter/material.dart';

import 'admin_screen.dart' show LogFn;
import 'csv_export.dart';
import 'main.dart' show sb;
import 'profile_view.dart';
import 'theme.dart';
import 'wizard.dart';

/// Search, filter, sort, bulk-select; approve, reject, edit, make admin, delete, export.
class MembersTab extends StatefulWidget {
  const MembersTab({super.key, required this.rows, required this.filterReq, required this.refresh, required this.reload, required this.log});
  final List<Map<String, dynamic>> rows;
  final ValueNotifier<String> filterReq;
  final VoidCallback refresh;
  final Future<void> Function() reload;
  final LogFn log;
  @override
  State<MembersTab> createState() => _MembersTabState();
}

class _MembersTabState extends State<MembersTab> {
  final _q = TextEditingController();
  late String _filter = widget.filterReq.value;
  String _sort = 'newest';
  bool _selecting = false, _busy = false;
  final _sel = <String>{};
  final String _me = sb.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    widget.filterReq.addListener(_onReq);
  }

  @override
  void dispose() {
    widget.filterReq.removeListener(_onReq);
    _q.dispose();
    super.dispose();
  }

  void _onReq() => setState(() => _filter = widget.filterReq.value);

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  // ---- list ----

  int _count(String f) => widget.rows.where((m) => _matches(m, f)).length;

  bool _matches(Map<String, dynamic> m, String f) => switch (f) {
        'admins' => m['is_admin'] == true,
        'pending' || 'approved' || 'rejected' => m['status'] == f,
        _ => true,
      };

  List<Map<String, dynamic>> get _view {
    final q = _q.text.trim().toLowerCase();
    final l = widget.rows.where((m) {
      if (!_matches(m, _filter)) return false;
      if (q.isEmpty) return true;
      final hay = [fullName(m), m['mob1'], m['email'], m['res_city'], m['res_state'], m['org_name'], m['profession'], '#${m['serial_no']}']
          .join(' ')
          .toLowerCase();
      return hay.contains(q);
    }).toList();
    switch (_sort) {
      case 'oldest':
        l.sort((a, b) => '${a['created_at']}'.compareTo('${b['created_at']}'));
      case 'name':
        l.sort((a, b) => fullName(a).toLowerCase().compareTo(fullName(b).toLowerCase()));
      case 'serial':
        l.sort((a, b) => (a['serial_no'] as num).compareTo(b['serial_no'] as num));
      default:
        l.sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
    }
    return l;
  }

  List<Map<String, dynamic>> get _selected => widget.rows.where((m) => _sel.contains(m['id'])).toList();

  // ---- dialogs ----

  Future<bool> _confirm(String title, String text, {String ok = 'Confirm', bool danger = false, String? typeWord}) async {
    final c = TextEditingController();
    final r = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(title),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text),
            if (typeWord != null) ...[
              const SizedBox(height: 14),
              TextField(controller: c, onChanged: (_) => set(() {}), decoration: InputDecoration(labelText: 'Type $typeWord to confirm')),
            ],
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(
              onPressed: (typeWord == null || c.text.trim() == typeWord) ? () => Navigator.pop(ctx, true) : null,
              child: Text(ok, style: TextStyle(color: danger ? brick : paddy)),
            ),
          ],
        ),
      ),
    );
    c.dispose();
    return r == true;
  }

  String _names(List<Map<String, dynamic>> ms) => ms.length == 1 ? fullName(ms.first) : '${ms.length} members';

  // ---- actions ----

  Future<void> _setStatus(List<Map<String, dynamic>> ms, String status) async {
    if (ms.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final ids = ms.map((m) => m['id']).toList();
      for (var i = 0; i < ids.length; i += 100) {
        await sb.from('profiles').update({'status': status}).inFilter('id', ids.sublist(i, i + 100 > ids.length ? ids.length : i + 100));
      }
      for (final m in ms) {
        m['status'] = status;
      }
      final verb = {'approved': 'Approved', 'rejected': 'Rejected', 'pending': 'Moved to pending'}[status]!;
      await widget.log(verb, _names(ms));
      _toast('$verb ${_names(ms)}.');
    } catch (_) {
      _toast('Couldn’t update. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
      widget.refresh();
    }
  }

  Future<void> _setAdmin(Map<String, dynamic> m, bool on) async {
    final ok = await _confirm(on ? 'Make ${m['first_name']} an admin?' : 'Remove admin access?',
        on ? 'They will be able to approve, edit and delete members and post news.' : '${fullName(m)} will become a regular member.',
        ok: on ? 'Make admin' : 'Remove admin');
    if (!ok) return;
    try {
      await sb.from('profiles').update({'is_admin': on}).eq('id', m['id']);
      m['is_admin'] = on;
      await widget.log(on ? 'Made admin' : 'Removed admin', fullName(m));
      _toast(on ? '${m['first_name']} is now an admin.' : 'Admin access removed.');
    } catch (_) {
      _toast('Couldn’t change admin access. There must always be at least one admin.');
    }
    widget.refresh();
  }

  Future<void> _delete(List<Map<String, dynamic>> ms) async {
    final targets = ms.where((m) => m['id'] != _me).toList();
    if (targets.isEmpty) return _toast('You can’t delete your own account from here.');
    final ok = await _confirm(
      targets.length == 1 ? 'Delete ${fullName(targets.first)}?' : 'Delete ${targets.length} members?',
      'This permanently removes their login, profile and photo. It can’t be undone.'
      '${targets.length != ms.length ? '\n\nYour own account was left out.' : ''}',
      ok: 'Delete permanently',
      danger: true,
      typeWord: targets.length > 1 ? 'DELETE' : null,
    );
    if (!ok) return;
    setState(() => _busy = true);
    final done = <Map<String, dynamic>>[];
    String? error;
    for (final m in targets) {
      try {
        try {
          await sb.storage.from('avatars').remove(['${m['id']}.jpg']);
        } catch (_) {/* no photo, or already gone */}
        await sb.rpc('delete_member', params: {'target': m['id']});
        done.add(m);
      } catch (e) {
        error = e.toString().replaceAll(RegExp(r'^.*message: '), '');
      }
    }
    widget.rows.removeWhere((m) => done.contains(m));
    _sel.removeAll(done.map((m) => m['id']));
    if (done.isNotEmpty) await widget.log('Deleted', _names(done));
    _toast(error == null ? 'Deleted ${_names(done)}.' : 'Deleted ${done.length} of ${targets.length}. $error');
    if (mounted) setState(() => _busy = false);
    widget.refresh();
  }

  Future<void> _edit(Map<String, dynamic> m) async {
    try {
      final full = await sb.from('profiles').select().eq('id', m['id']).single();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ProfileWizard(initial: full, targetId: m['id'], onSaved: () async {
          await widget.log('Edited details', fullName(m));
          await widget.reload();
        }),
      ));
    } catch (_) {
      _toast('Couldn’t open this profile. Try again.');
    }
  }

  void _open(Map<String, dynamic> m) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => Scaffold(appBar: AppBar(), body: SafeArea(child: ProfileView(id: m['id']))),
      ));

  Future<void> _export({List<Map<String, dynamic>>? only}) async {
    setState(() => _busy = true);
    try {
      _toast(await exportProfilesCsv(ids: only?.map((m) => m['id'] as String).toList()));
    } catch (e) {
      _toast('Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggle(String id) => setState(() {
        _sel.contains(id) ? _sel.remove(id) : _sel.add(id);
        if (_sel.isEmpty) _selecting = false;
      });

  // ---- UI ----

  @override
  Widget build(BuildContext context) {
    final view = _view;
    final filters = const {'all': 'All', 'pending': 'Pending', 'approved': 'Approved', 'rejected': 'Rejected', 'admins': 'Admins'};
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search name, phone, email, city, #serial',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _q.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_q.clear)),
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'newest', child: Text('Newest first')),
              PopupMenuItem(value: 'oldest', child: Text('Oldest first')),
              PopupMenuItem(value: 'name', child: Text('Name A to Z')),
              PopupMenuItem(value: 'serial', child: Text('Serial number')),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              if (v == 'select') setState(() => _selecting = !_selecting);
              if (v == 'shown') _export(only: view);
              if (v == 'all') _export();
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'select', child: Text(_selecting ? 'Stop selecting' : 'Select members')),
              PopupMenuItem(value: 'shown', child: Text('Export these ${view.length} (CSV)')),
              const PopupMenuItem(value: 'all', child: Text('Export everyone (CSV)')),
            ],
          ),
        ]),
      ),
      SizedBox(
        height: 52,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(20, 8, 20, 8), children: [
          for (final e in filters.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('${e.value} (${_count(e.key)})'),
                selected: _filter == e.key,
                selectedColor: paddy.withValues(alpha: .16),
                onSelected: (_) => setState(() => _filter = e.key),
              ),
            ),
        ]),
      ),
      if (_selecting)
        Container(
          color: paddy.withValues(alpha: .08),
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
            IconButton(tooltip: 'Done', icon: const Icon(Icons.close), onPressed: () => setState(() {
                  _selecting = false;
                  _sel.clear();
                })),
            Text('${_sel.length} selected', style: const TextStyle(fontWeight: FontWeight.w600)),
            TextButton(onPressed: () => setState(() => _sel.addAll(view.map((m) => m['id'] as String))), child: const Text('Select all shown')),
            TextButton(onPressed: _busy || _sel.isEmpty ? null : () => _setStatus(_selected, 'approved'), child: const Text('Approve')),
            TextButton(onPressed: _busy || _sel.isEmpty ? null : () => _setStatus(_selected, 'rejected'), child: const Text('Reject')),
            TextButton(onPressed: _busy || _sel.isEmpty ? null : () => _export(only: _selected), child: const Text('Export')),
            TextButton(
              onPressed: _busy || _sel.isEmpty ? null : () => _delete(_selected),
              child: const Text('Delete', style: TextStyle(color: brick)),
            ),
          ]),
        ),
      if (_busy) const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: view.isEmpty
            ? Center(child: Text(_q.text.isEmpty ? 'No members here.' : 'No one matches that search.'))
            : RefreshIndicator(
                onRefresh: widget.reload,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 12, 20),
                  itemCount: view.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: soil.withValues(alpha: .08)),
                  itemBuilder: (_, i) => _tile(view[i]),
                ),
              ),
      ),
    ]);
  }

  Widget _chip(String text, Color c) => Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 12, color: c, fontWeight: FontWeight.w600)),
      );

  Widget _tile(Map<String, dynamic> m) {
    final id = m['id'] as String;
    final status = m['status'] as String;
    final isMe = id == _me;
    final place = [m['res_city'], m['res_state']].where((e) => e != null && '$e'.isNotEmpty).join(', ');
    return InkWell(
      onTap: _selecting ? () => _toggle(id) : () => _open(m),
      onLongPress: () => setState(() {
        _selecting = true;
        _sel.add(id);
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          if (_selecting)
            Checkbox(value: _sel.contains(id), activeColor: paddy, onChanged: (_) => _toggle(id))
          else
            Avatar(url: m['photo_url'], name: '${m['first_name']} ${m['surname']}', radius: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${fullName(m)}${isMe ? ' (you)' : ''}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              Text([m['mob1'], place].where((e) => e != null && '$e'.isNotEmpty).join('  |  '), style: TextStyle(color: soil.withValues(alpha: .65))),
              const SizedBox(height: 4),
              Row(children: [
                _chip(status[0].toUpperCase() + status.substring(1), status == 'approved' ? paddy : status == 'rejected' ? brick : const Color(0xFF9A6B00)),
                if (m['is_admin'] == true) _chip('Admin', soil),
                Text('#${m['serial_no']}', style: TextStyle(color: soil.withValues(alpha: .45), fontSize: 12)),
              ]),
            ]),
          ),
          if (!_selecting)
            PopupMenuButton<String>(
              onSelected: (v) {
                switch (v) {
                  case 'view': _open(m);
                  case 'edit': _edit(m);
                  case 'approved' || 'rejected' || 'pending': _setStatus([m], v);
                  case 'admin': _setAdmin(m, m['is_admin'] != true);
                  case 'delete': _delete([m]);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'view', child: Text('View profile')),
                const PopupMenuItem(value: 'edit', child: Text('Edit details')),
                if (status != 'approved') const PopupMenuItem(value: 'approved', child: Text('Approve')),
                if (status != 'rejected') PopupMenuItem(value: 'rejected', child: Text(status == 'approved' ? 'Remove access' : 'Reject')),
                if (status != 'pending') const PopupMenuItem(value: 'pending', child: Text('Move to pending')),
                if (!isMe) PopupMenuItem(value: 'admin', child: Text(m['is_admin'] == true ? 'Remove admin' : 'Make admin')),
                if (!isMe) const PopupMenuItem(value: 'delete', child: Text('Delete member', style: TextStyle(color: brick))),
              ],
            ),
        ]),
      ),
    );
  }
}
