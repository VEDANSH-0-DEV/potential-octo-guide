import 'dart:async';

import 'package:flutter/material.dart';

import 'main.dart' show sb;
import 'profile_view.dart';
import 'theme.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});
  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  static const _cols = 'id,serial_no,title,first_name,second_name,surname,profession,designation,org_name,res_city,res_state,photo_url';
  final _search = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _rows = [];
  List<String> _states = [];
  String? _state;
  bool _loading = true, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadStates();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadStates() async {
    try {
      final r = await sb.from('profiles').select('res_state').not('res_state', 'is', null).eq('status', 'approved');
      final s = r.map((e) => (e['res_state'] as String).trim()).where((e) => e.isNotEmpty).toSet().toList()..sort();
      if (mounted) setState(() => _states = s);
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      var q = sb.from('profiles').select(_cols).eq('status', 'approved');
      final s = _search.text.trim().replaceAll(RegExp(r'[,()%*]'), ' ');
      if (s.isNotEmpty) {
        q = q.or('first_name.ilike.%$s%,second_name.ilike.%$s%,surname.ilike.%$s%,'
            'org_name.ilike.%$s%,profession.ilike.%$s%,res_city.ilike.%$s%');
      }
      if (_state != null) q = q.eq('res_state', _state!);
      final rows = await q.order('serial_no').limit(300);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onType(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(children: [
                const AppLogo(size: 36),
                const SizedBox(width: 12),
                Text('Members', style: Theme.of(context).textTheme.headlineMedium),
                const Spacer(),
                if (!_loading) Text('${_rows.length} found', style: TextStyle(color: soil.withValues(alpha: .6))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _search,
                onChanged: _onType,
                decoration: InputDecoration(
                  hintText: 'Search name, city, work or organisation',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            _load();
                            setState(() {});
                          },
                        ),
                ),
              ),
            ),
            if (_states.isNotEmpty)
              SizedBox(
                height: 54,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  children: [
                    for (final s in _states)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(s),
                          selected: _state == s,
                          selectedColor: paddy.withValues(alpha: .16),
                          checkmarkColor: paddy,
                          onSelected: (on) {
                            setState(() => _state = on ? s : null);
                            _load();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(child: _body()),
          ]),
        ),
      );

  Widget _body() {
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
    if (_rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            _search.text.isEmpty && _state == null
                ? 'No members yet. Yours will be the first profile.'
                : 'No one matches that. Try a shorter name or clear the state filter.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        itemCount: _rows.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: soil.withValues(alpha: .08)),
        itemBuilder: (_, i) {
          final m = _rows[i];
          final name = fullName(m);
          final work = [m['designation'], m['profession'], m['org_name']].where((e) => e != null && '$e'.isNotEmpty).join(', ');
          final place = [m['res_city'], m['res_state']].where((e) => e != null && '$e'.isNotEmpty).join(', ');
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(vertical: 6),
            leading: Avatar(url: m['photo_url'], name: '${m['first_name']} ${m['surname']}', radius: 26),
            title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            subtitle: Text([work, place].where((e) => e.isNotEmpty).join('\n'), maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: Text('#${m['serial_no']}', style: TextStyle(color: soil.withValues(alpha: .45))),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => Scaffold(appBar: AppBar(), body: SafeArea(child: ProfileView(id: m['id']))),
            )),
          );
        },
      ),
    );
  }
}
