import 'package:intl/intl.dart';

/// One person ready to import.
class ImportRow {
  ImportRow(this.line, this.email, this.mobile, this.data, this.notes);
  final int line;
  final String email; // lowercase
  final String mobile; // the 10 digits that become their first password
  final Map<String, dynamic> data;
  final List<String> notes;
}

class ImportSkip {
  ImportSkip(this.line, this.reason, this.who);
  final int line;
  final String reason;
  final String who;
}

class ImportPlan {
  ImportPlan(this.total, this.ready, this.skipped, this.unknownHeaders);
  final int total;
  final List<ImportRow> ready;
  final List<ImportSkip> skipped;
  final List<String> unknownHeaders;
}

const _ignore = '_ignore';

/// Normalised header text -> profile field. Handles the old app's headers and this app's own export.
const _syn = <String, String>{
  'serialno': _ignore, 'slno': _ignore, 'sno': _ignore, 'status': _ignore, 'srno': _ignore,
  'title': 'title', 'salutation': 'title',
  'firstname': 'first_name', 'secondname': 'second_name', 'middlename': 'second_name',
  'surname': 'surname', 'surnameorgotra': 'surname', 'gotra': 'surname', 'lastname': 'surname',
  'name': 'full_name', 'fullname': 'full_name',
  'emailid': 'email', 'email': 'email', 'emailaddress': 'email',
  'emailid2': 'email2', 'email2': 'email2', 'secondemail': 'email2',
  'profession': 'profession', 'designation': 'designation',
  'depttorgcompanyname': 'org_name', 'deptorgcompanyname': 'org_name', 'orgname': 'org_name',
  'organisation': 'org_name', 'organization': 'org_name', 'department': 'org_name', 'company': 'org_name',
  'ministry': 'ministry',
  'addressoff': 'off_address', 'officeaddress': 'off_address', 'addressoffice': 'off_address',
  'addressres': 'res_address', 'residenceaddress': 'res_address', 'residentialaddress': 'res_address', 'addressresidence': 'res_address',
  'permanentaddress': 'perm_address', 'addresspermanent': 'perm_address',
  'officecity': 'off_city', 'officestate': 'off_state', 'officepincode': 'off_pin',
  'residencecity': 'res_city', 'residencestate': 'res_state', 'residencepincode': 'res_pin',
  'permanentcity': 'perm_city', 'permanentstate': 'perm_state',
  'teloff': 'tel_off', 'telephoneoff': 'tel_off', 'teloffice': 'tel_off', 'officephone': 'tel_off',
  'telres': 'tel_res', 'telephoneres': 'tel_res', 'telresidence': 'tel_res', 'homephone': 'tel_res',
  'mob1': 'mob1', 'mobile1': 'mob1', 'mobile': 'mob1', 'mobileno': 'mob1', 'mobilenumber': 'mob1', 'phone': 'mob1',
  'mob2': 'mob2', 'mobile2': 'mob2',
  'fathersname': 'father_name', 'fathername': 'father_name',
  'dateofbirth': 'dob', 'dob': 'dob', 'birthdate': 'dob',
  'spousedetails': 'spouse_text', 'spouse': 'spouse_text', 'spousename': 'sp_name',
  'spouseprofession': 'sp_profession', 'spousemobile': 'sp_mob',
  'childrendetails': 'children_text', 'children': 'children_text',
  'profilephoto': 'photo_url', 'photourl': 'photo_url', 'photo': 'photo_url',
};

String _key(String h) => h.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

List<List<String>> parseCsv(String input) {
  final text = input.startsWith('\uFEFF') ? input.substring(1) : input;
  final first = text.split('\n').first;
  int c(String d) => d.allMatches(first).length;
  final delim = (c(';') > c(',') && c(';') >= c('\t')) ? ';' : (c('\t') > c(',') ? '\t' : ',');
  final rows = <List<String>>[];
  var row = <String>[];
  final f = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          f.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        f.write(ch);
      }
    } else if (ch == '"') {
      quoted = true;
    } else if (ch == delim) {
      row.add(f.toString());
      f.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(f.toString());
      f.clear();
      rows.add(row);
      row = <String>[];
    } else {
      f.write(ch);
    }
  }
  if (f.isNotEmpty || row.isNotEmpty) {
    row.add(f.toString());
    rows.add(row);
  }
  return rows.where((r) => r.any((x) => x.trim().isNotEmpty)).toList();
}

/// Works out which profile field each column is. Repeated "City / State / Pin Code"
/// columns belong to whichever address column came just before them.
List<String?> mapHeaders(List<String> headers) {
  String ctx = 'res';
  final out = <String?>[];
  for (final h in headers) {
    final k = _key(h);
    var field = _syn[k];
    if (field != null && field.endsWith('_address')) ctx = field.substring(0, field.indexOf('_'));
    if (field == null) {
      if (k == 'city' || k == 'town') {
        field = '${ctx}_city';
      } else if (k == 'state') {
        field = '${ctx}_state';
      } else if ((k == 'pincode' || k == 'pin' || k == 'zip' || k == 'postalcode') && ctx != 'perm') {
        field = '${ctx}_pin';
      }
    }
    out.add(field);
  }
  return out;
}

String? parseDob(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;

  int year(String y) {
    var n = int.parse(y);
    if (y.length <= 2) n += (n <= DateTime.now().year % 100) ? 2000 : 1900;
    return n;
  }

  DateTime? make(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31 || y < 1900) return null;
    final dt = DateTime(y, m, d);
    if (dt.month != m || dt.isAfter(DateTime.now())) return null;
    return dt;
  }

  DateTime? dt;
  final iso = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(s);
  final dmy = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})$').firstMatch(s);
  final named = RegExp(r'^(\d{1,2})[ \-]([A-Za-z]{3,9})[ \-,]*(\d{2,4})$').firstMatch(s);
  if (iso != null) {
    dt = make(int.parse(iso[1]!), int.parse(iso[2]!), int.parse(iso[3]!));
  } else if (dmy != null) {
    dt = make(year(dmy[3]!), int.parse(dmy[2]!), int.parse(dmy[1]!)); // day first, as in India
  } else if (named != null) {
    const months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
    final mi = months.indexOf(named[2]!.toLowerCase().substring(0, 3));
    if (mi >= 0) dt = make(year(named[3]!), mi + 1, int.parse(named[1]!));
  }
  return dt == null ? null : DateFormat('yyyy-MM-dd').format(dt);
}

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Last 10 digits, or null if there aren't 10.
String? tenDigits(String s) {
  final d = _digits(s);
  return d.length >= 10 ? d.substring(d.length - 10) : null;
}

ImportPlan planImport(String text, {required Set<String> existingEmails}) {
  final grid = parseCsv(text);
  if (grid.length < 2) return ImportPlan(0, [], [], []);
  final map = mapHeaders(grid.first);
  final unknown = <String>[
    for (var i = 0; i < map.length; i++)
      if (map[i] == null && grid.first[i].trim().isNotEmpty) grid.first[i].trim()
  ];
  final ready = <ImportRow>[];
  final skipped = <ImportSkip>[];
  final seen = <String>{};

  for (var r = 1; r < grid.length; r++) {
    final line = r + 1;
    final cells = grid[r];
    final d = <String, String>{};
    for (var c = 0; c < cells.length && c < map.length; c++) {
      final field = map[c];
      if (field == null || field == _ignore) continue;
      final v = cells[c].trim();
      if (v.isNotEmpty) d.putIfAbsent(field, () => v);
    }
    // A single "Name" column: first word is the first name, the rest the surname.
    if (!d.containsKey('first_name') && d.containsKey('full_name')) {
      final parts = d['full_name']!.split(RegExp(r'\s+'));
      d['first_name'] = parts.first;
      if (parts.length > 1) d.putIfAbsent('surname', () => parts.sublist(1).join(' '));
    }
    final who = [d['first_name'], d['surname']].where((e) => e != null).join(' ');
    final email = (d['email'] ?? '').toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      skipped.add(ImportSkip(line, email.isEmpty ? 'No email address' : 'Email doesn’t look right ($email)', who));
      continue;
    }
    final mobile = tenDigits(d['mob1'] ?? '');
    if (mobile == null) {
      skipped.add(ImportSkip(line, 'Mobile 1 needs 10 digits', who));
      continue;
    }
    if (!d.containsKey('first_name')) {
      skipped.add(ImportSkip(line, 'No first name', email));
      continue;
    }
    if (!seen.add(email)) {
      skipped.add(ImportSkip(line, 'Email appears twice in this file', who));
      continue;
    }
    if (existingEmails.contains(email)) {
      skipped.add(ImportSkip(line, 'Already a member', who));
      continue;
    }

    final notes = <String>[];
    String? s(String k) => d[k];
    final data = <String, dynamic>{
      'title': s('title'),
      'first_name': s('first_name'),
      'second_name': s('second_name'),
      'surname': s('surname') ?? '',
      'email': email,
      'email2': s('email2')?.toLowerCase(),
      'profession': s('profession'),
      'designation': s('designation'),
      'org_name': s('org_name'),
      'ministry': s('ministry'),
      'off_address': s('off_address'), 'off_city': s('off_city'), 'off_state': s('off_state'), 'off_pin': s('off_pin'),
      'res_address': s('res_address'), 'res_city': s('res_city'), 'res_state': s('res_state'), 'res_pin': s('res_pin'),
      'perm_address': s('perm_address'), 'perm_city': s('perm_city'), 'perm_state': s('perm_state'),
      'tel_off': s('tel_off'), 'tel_res': s('tel_res'),
      'mob1': mobile,
      'mob2': d['mob2'] == null ? null : (tenDigits(d['mob2']!) ?? d['mob2']),
      'father_name': s('father_name'),
    };
    if (d.containsKey('dob')) {
      final dob = parseDob(d['dob']!);
      if (dob == null) {
        notes.add('Date of birth "${d['dob']}" not understood, left blank');
      } else {
        data['dob'] = dob;
      }
    }
    final spName = s('sp_name') ?? s('spouse_text');
    if (spName != null) {
      data['spouse'] = {'name': spName, 'profession': s('sp_profession') ?? '', 'mobile': s('sp_mob') ?? ''};
    }
    final kids = <Map<String, String>>[];
    var parts = (s('children_text') ?? '').split(RegExp(r'[;|\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (parts.length == 1 && parts.first.contains(',')) {
      parts = parts.first.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }
    for (final p in parts) {
      final m = RegExp(r'^(.*?)\s*\((\d{1,2})\)$').firstMatch(p);
      kids.add({'name': m != null ? m[1]!.trim() : p, 'age': m != null ? m[2]! : ''});
    }
    data['children'] = kids;
    final photo = s('photo_url');
    if (photo != null && photo.startsWith('http')) data['photo_url'] = photo;
    data.removeWhere((k, v) => v == null);
    ready.add(ImportRow(line, email, mobile, data, notes));
  }
  return ImportPlan(grid.length - 1, ready, skipped, unknown);
}
