import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'main.dart' show sb;
import 'theme.dart';

/// Announcements from the admins. Everyone approved can read; admins can post.
class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key, required this.isAdmin, required this.authorName});
  final bool isAdmin;
  final String authorName;
  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true, _failed = false;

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
      final r = await sb
          .from('announcements')
          .select()
          .order('pinned', ascending: false)
          .order('created_at', ascending: false)
          .limit(100);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(r));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _compose([Map<String, dynamic>? existing]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: morning,
      builder: (_) => _Composer(existing: existing, authorName: widget.authorName),
    );
    if (saved == true) _load();
  }

  Future<void> _togglePin(Map<String, dynamic> r) async {
    try {
      await sb.from('announcements').update({'pinned': !(r['pinned'] == true)}).eq('id', r['id']);
      _load();
    } catch (_) {
      _toast('Couldn’t update the post.');
    }
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this post?'),
        content: Text('“${r['title']}” will be removed for everyone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: brick)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await sb.from('announcements').delete().eq('id', r['id']);
      _load();
    } catch (_) {
      _toast('Couldn’t delete the post.');
    }
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(children: [
                Text('News', style: Theme.of(context).textTheme.headlineMedium),
                const Spacer(),
                if (widget.isAdmin)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                    onPressed: _compose,
                    icon: const Icon(Icons.add, size: 20),
                    label: const Text('New post'),
                  ),
              ]),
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
          const Text('Couldn’t load the news.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Try again')),
        ]),
      );
    }
    if (_rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(widget.isAdmin ? 'Nothing posted yet. Use New post to tell members something.' : 'No announcements yet.',
              textAlign: TextAlign.center),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: _rows.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final r = _rows[i];
          final pinned = r['pinned'] == true;
          final when = DateFormat('d MMM yyyy').format(DateTime.parse(r['created_at']).toLocal());
          return Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border(left: BorderSide(color: pinned ? turmeric : soil.withValues(alpha: .12), width: 4)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(r['title'], style: Theme.of(context).textTheme.titleLarge)),
                if (widget.isAdmin)
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'edit') _compose(r);
                      if (v == 'pin') _togglePin(r);
                      if (v == 'delete') _delete(r);
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'pin', child: Text(pinned ? 'Unpin' : 'Pin to top')),
                      const PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  )
                else
                  const SizedBox(width: 8),
              ]),
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 2),
                child: Text(
                  [if (pinned) 'Pinned', when, if (r['author_name'] != null) 'by ${r['author_name']}'].join(', '),
                  style: TextStyle(color: soil.withValues(alpha: .55), fontSize: 13),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 10, right: 8),
                child: SelectableText(r['body'], style: const TextStyle(fontSize: 15.5, height: 1.45)),
              ),
            ]),
          );
        },
      ),
    );
  }
}

class _Composer extends StatefulWidget {
  const _Composer({this.existing, required this.authorName});
  final Map<String, dynamic>? existing;
  final String authorName;
  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  late final _title = TextEditingController(text: widget.existing?['title'] ?? '');
  late final _body = TextEditingController(text: widget.existing?['body'] ?? '');
  late bool _pinned = widget.existing?['pinned'] == true;
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      setState(() => _error = 'Add a title and a message.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = {'title': _title.text.trim(), 'body': _body.text.trim(), 'pinned': _pinned};
      if (widget.existing == null) {
        await sb.from('announcements').insert({...data, 'author_name': widget.authorName});
      } else {
        await sb.from('announcements').update(data).eq('id', widget.existing!['id']);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      setState(() {
        _busy = false;
        _error = 'Couldn’t post. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.existing == null ? 'New post' : 'Edit post', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 14),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _body,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pin to top'),
              value: _pinned,
              onChanged: (x) => setState(() => _pinned = x),
            ),
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: const TextStyle(color: brick))),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(widget.existing == null ? 'Post' : 'Save changes'),
              ),
            ),
          ]),
        ),
      );
}
