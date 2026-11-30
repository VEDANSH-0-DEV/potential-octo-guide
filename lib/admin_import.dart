import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'admin_screen.dart' show LogFn;
import 'csv_export.dart';
import 'csv_import.dart';
import 'main.dart' show sb;
import 'theme.dart';

/// Import people from a CSV. They sign in with their email and 10-digit mobile number,
/// and their profile is created (and approved) the first time they do.
class ImportTab extends StatefulWidget {
  const ImportTab({super.key, required this.existingEmails, required this.log});
  final Set<String> existingEmails;
  final LogFn log;
  @override
  State<ImportTab> createState() => _ImportTabState();
}

class _ImportTabState extends State<ImportTab> {
  String? _fileName;
  ImportPlan? _plan;
  bool _busy = false;
  double? _progress;
  int? _waiting, _claimed;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _loadCounts() async {
    try {
      var waiting = 0, claimed = 0;
      for (var from = 0;; from += 1000) {
        final page = await sb.from('member_import').select('claimed_by').range(from, from + 999);
        for (final r in page) {
          if (r['claimed_by'] == null) {
            waiting++;
          } else {
            claimed++;
          }
        }
        if (page.length < 1000) break;
      }
      if (mounted) {
        setState(() {
          _waiting = waiting;
          _claimed = claimed;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _waiting = _claimed = null);
    }
  }

  Future<void> _pick() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt'], withData: true);
      if (r == null) return;
      final bytes = r.files.single.bytes;
      if (bytes == null) return _toast('Couldn’t read that file.');
      final plan = planImport(utf8.decode(bytes, allowMalformed: true), existingEmails: widget.existingEmails);
      setState(() {
        _fileName = r.files.single.name;
        _plan = plan;
      });
    } catch (e) {
      _toast('Couldn’t open the file: $e');
    }
  }

  Future<void> _template() async {
    const header = 'Title,First Name,Second Name,Surname (Or Gotra),Email Id,Email Id - 2,Profession,Designation,'
        'Deptt/Org/Company Name,Ministry,Address (Off),Office City,Office State,Office Pin Code,Address (Res),'
        'Residence City,Residence State,Residence Pin Code,Permanent Address,Permanent City,Permanent State,'
        'Tel (Off),Tel (Res),Mob-1,Mob-2,Father\'s Name,Date of Birth,Spouse Details,Children Details';
    const sample = 'Mr.,Ravi,Kumar,Sharma,ravi@example.com,,Engineer,Manager,ABC Ltd,,12 MG Road,Lucknow,Uttar Pradesh,226001,'
        '45 Gomti Nagar,Lucknow,Uttar Pradesh,226010,Village Rampur,Barabanki,Uttar Pradesh,,,9876543210,,Mohan Sharma,'
        '15/08/1985,Sunita Sharma,Aarav (10); Diya (7)';
    try {
      _toast(await saveCsvFile('parivar_parichay_import_template.csv', '$header\r\n$sample'));
    } catch (e) {
      _toast('Couldn’t save the template: $e');
    }
  }

  Future<void> _import() async {
    final plan = _plan;
    if (plan == null || plan.ready.isEmpty) return;
    setState(() {
      _busy = true;
      _progress = 0;
    });
    try {
      final rows = plan.ready.map((r) => {'email': r.email, 'mobile': r.mobile, 'data': r.data}).toList();
      for (var i = 0; i < rows.length; i += 200) {
        final end = i + 200 > rows.length ? rows.length : i + 200;
        await sb.from('member_import').upsert(rows.sublist(i, end), onConflict: 'email');
        if (mounted) setState(() => _progress = end / rows.length);
      }
      await widget.log('Imported from CSV', '${rows.length} people ($_fileName)');
      _toast('${rows.length} people are ready to sign in.');
      setState(() {
        _plan = null;
        _fileName = null;
      });
      _loadCounts();
    } catch (e) {
      _toast('Import stopped: $e\nHave you run supabase/import.sql?');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  Future<void> _clearWaiting() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove waiting imports?'),
        content: const Text('People who haven’t signed in yet will be removed from the import list. Members who already signed in are not affected.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove', style: TextStyle(color: brick))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await sb.from('member_import').delete().isFilter('claimed_by', null);
      await widget.log('Cleared unclaimed imports', '${_waiting ?? 0} people');
      _toast('Removed.');
      _loadCounts();
    } catch (_) {
      _toast('Couldn’t remove them. Try again.');
    }
  }

  Widget _card(Widget child, {Color? color}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: color ?? Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: soil.withValues(alpha: .08)),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return ListView(padding: const EdgeInsets.all(20), children: [
      _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Import people from a CSV', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Each person signs in with their email and their 10-digit mobile number as the password. '
              'Their profile is created and approved the first time they sign in, and they can change the password afterwards.'),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.upload_file),
              label: const Text('Choose CSV file'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
              onPressed: _busy ? null : _template,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Download template'),
            ),
          ]),
        ]),
        color: turmeric.withValues(alpha: .12),
      ),
      if (plan != null) ...[
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_fileName ?? 'File', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Text('${plan.total} rows found'),
          Text('${plan.ready.length} ready to import', style: const TextStyle(color: paddy, fontWeight: FontWeight.w600)),
          if (plan.skipped.isNotEmpty) Text('${plan.skipped.length} will be skipped', style: const TextStyle(color: brick, fontWeight: FontWeight.w600)),
          if (plan.ready.any((r) => r.notes.isNotEmpty)) Text('${plan.ready.where((r) => r.notes.isNotEmpty).length} imported with a small note'),
          if (plan.unknownHeaders.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Columns not recognised and ignored: ${plan.unknownHeaders.join(', ')}', style: TextStyle(color: soil.withValues(alpha: .65), fontSize: 13)),
          ],
          if (_busy && _progress != null) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: _progress, color: paddy),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy || plan.ready.isEmpty ? null : _import,
              child: Text(plan.ready.isEmpty ? 'Nothing to import' : 'Import ${plan.ready.length} people'),
            ),
          ),
        ])),
        if (plan.skipped.isNotEmpty)
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Skipped rows', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final s in plan.skipped.take(40))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text('Row ${s.line}${s.who.isNotEmpty ? ' (${s.who})' : ''}: ${s.reason}'),
              ),
            if (plan.skipped.length > 40) Text('…and ${plan.skipped.length - 40} more', style: TextStyle(color: soil.withValues(alpha: .6))),
          ])),
        if (plan.ready.any((r) => r.notes.isNotEmpty))
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Notes', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final r in plan.ready.where((r) => r.notes.isNotEmpty).take(20))
              Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('Row ${r.line}: ${r.notes.join('; ')}')),
          ])),
      ],
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Imported so far', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (_waiting == null)
          const Text('Couldn’t load counts. Have you run supabase/import.sql?')
        else ...[
          Text('$_waiting waiting for their first sign-in'),
          Text('$_claimed have signed in'),
          if (_waiting! > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: _clearWaiting, child: const Text('Remove the ones still waiting', style: TextStyle(color: brick))),
            ),
        ],
      ])),
      Text(
        'Tips: Mobile 1 and an email are needed for every person. Dates can be 15/08/1985 or 1985-08-15. '
        'Separate children with a semicolon, like “Aarav (10); Diya (7)”. Running the same file twice is safe.',
        style: TextStyle(color: soil.withValues(alpha: .6), fontSize: 13),
      ),
    ]);
  }
}
