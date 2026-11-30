import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'main.dart' show sb;
import 'theme.dart';

const _columns = <String, String>{
  'serial_no': 'Serial No',
  'status': 'Status',
  'title': 'Title',
  'first_name': 'First Name',
  'second_name': 'Second Name',
  'surname': 'Surname (Or Gotra)',
  'email': 'Email Id',
  'email2': 'Email Id - 2',
  'profession': 'Profession',
  'designation': 'Designation',
  'org_name': 'Deptt/Org/Company Name',
  'ministry': 'Ministry',
  'off_address': 'Address (Off)',
  'off_city': 'Office City',
  'off_state': 'Office State',
  'off_pin': 'Office Pin Code',
  'res_address': 'Address (Res)',
  'res_city': 'Residence City',
  'res_state': 'Residence State',
  'res_pin': 'Residence Pin Code',
  'perm_address': 'Permanent Address',
  'perm_city': 'Permanent City',
  'perm_state': 'Permanent State',
  'tel_off': 'Tel (Off)',
  'tel_res': 'Tel (Res)',
  'mob1': 'Mob-1',
  'mob2': 'Mob-2',
  'father_name': 'Father\'s Name',
  'dob': 'Date of Birth',
};

String _cell(dynamic v) {
  var s = (v ?? '').toString();
  // Stops spreadsheets treating text as a formula.
  if (s.startsWith('=') || s.startsWith('@')) s = "'$s";
  return s.contains(RegExp(r'[",\r\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

/// Builds the CSV for all profiles ([status] null = everyone), then shares it
/// (Android/iOS) or saves it to Downloads (Windows). Returns a message to show.
Future<String> exportProfilesCsv({String? status, List<String>? ids}) async {
  final rows = <Map<String, dynamic>>[];
  for (var from = 0;; from += 1000) {
    var q = sb.from('profiles').select();
    if (status != null) q = q.eq('status', status);
    final page = await q.order('serial_no').range(from, from + 999);
    rows.addAll(List<Map<String, dynamic>>.from(page));
    if (page.length < 1000) break;
  }
  if (ids != null) {
    final keep = ids.toSet();
    rows.retainWhere((r) => keep.contains(r['id']));
  }
  if (rows.isEmpty) return 'Nothing to export yet.';

  final header = [..._columns.values, 'Spouse Name', 'Spouse Profession', 'Spouse Mobile', 'Children', 'Photo URL'];
  final lines = <String>[header.map(_cell).join(',')];
  for (final r in rows) {
    final sp = r['spouse'] is Map ? r['spouse'] as Map : const {};
    final kids = (r['children'] as List? ?? [])
        .map((k) => '${k['name']}${'${k['age']}'.isNotEmpty ? ' (${k['age']})' : ''}')
        .join('; ');
    lines.add([
      ..._columns.keys.map((k) => r[k]),
      sp['name'], sp['profession'], sp['mobile'], kids, r['photo_url'],
    ].map(_cell).join(','));
  }

  final name = 'parivar_parichay_${ids != null ? 'selected' : (status ?? 'all')}_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.csv';
  final where = await saveCsvFile(name, lines.join('\r\n'));
  return '${rows.length} members exported. $where';
}

/// Shares the file (Android/iOS) or saves it to Downloads (Windows). Returns a short message.
Future<String> saveCsvFile(String name, String content) async {
  // BOM so Excel reads Hindi and other non-English text correctly.
  final bytes = [0xEF, 0xBB, 0xBF, ...utf8.encode(content)];
  if (Platform.isAndroid || Platform.isIOS) {
    final file = File('${(await getTemporaryDirectory()).path}/$name');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')], subject: name);
    return 'Choose where to save it.';
  }
  final dir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(bytes);
  return 'Saved to ${file.path}';
}

// Used by the admin screen for the age column in lists.
int? ageForRow(Map<String, dynamic> r) => ageOf(r['dob']);
