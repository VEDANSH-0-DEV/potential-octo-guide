import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'main.dart' show sb;
import 'theme.dart';

/// Six-step profile form. Pass [initial] to edit an existing profile.
class ProfileWizard extends StatefulWidget {
  const ProfileWizard({super.key, this.initial, this.targetId, required this.onSaved});
  final Map<String, dynamic>? initial;

  /// Set when an admin edits another member's profile.
  final String? targetId;
  final VoidCallback onSaved;
  @override
  State<ProfileWizard> createState() => _ProfileWizardState();
}

class _ProfileWizardState extends State<ProfileWizard> {
  final _formKey = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  final _children = <Map<String, TextEditingController>>[];
  int _step = 0;
  bool _sameAddr = false, _hasSpouse = false, _saving = false;
  String _title = 'Mr.';
  Uint8List? _photo;
  String? _photoUrl;

  static const _stepNames = ['About you', 'Work', 'Contact', 'Addresses', 'Family', 'Check and save'];
  static const _titles = ['Mr.', 'Mrs.', 'Ms.', 'Dr.', 'Prof.', 'Shri', 'Smt.', 'Col.', 'Capt.', 'Er.', 'Adv.'];

  TextEditingController c(String k) => _c.putIfAbsent(k, () => TextEditingController());
  String v(String k) => c(k).text.trim();

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    if (p == null) return;
    for (final e in p.entries) {
      if (e.value is String) c(e.key).text = e.value;
    }
    if (_titles.contains(p['title'])) _title = p['title'];
    _photoUrl = p['photo_url'];
    final sp = p['spouse'];
    if (sp is Map) {
      _hasSpouse = true;
      c('sp_name').text = sp['name'] ?? '';
      c('sp_profession').text = sp['profession'] ?? '';
      c('sp_mob').text = sp['mobile'] ?? '';
    }
    for (final k in (p['children'] as List? ?? [])) {
      _children.add({
        'name': TextEditingController(text: k['name'] ?? ''),
        'age': TextEditingController(text: '${k['age'] ?? ''}'),
      });
    }
    _sameAddr = v('perm_address').isNotEmpty &&
        v('perm_address') == v('res_address') &&
        v('perm_city') == v('res_city') &&
        v('perm_state') == v('res_state');
  }

  @override
  void dispose() {
    for (final t in _c.values) {
      t.dispose();
    }
    for (final m in _children) {
      for (final t in m.values) {
        t.dispose();
      }
    }
    super.dispose();
  }

  // ---- small building blocks ----

  Widget f(String k, String label, {bool req = false, TextInputType? kb, int lines = 1, int? max, String? Function(String)? check}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: c(k),
          keyboardType: kb,
          maxLines: lines,
          maxLength: max,
          textCapitalization: kb == TextInputType.emailAddress ? TextCapitalization.none : TextCapitalization.words,
          decoration: InputDecoration(labelText: req ? '$label *' : label, counterText: ''),
          validator: (x) {
            final s = (x ?? '').trim();
            if (req && s.isEmpty) return 'Required';
            if (s.isNotEmpty && check != null) return check(s);
            return null;
          },
        ),
      );

  Widget pair(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ]);

  Widget heading(String t) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 12),
        child: Text(t, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: paddy)),
      );

  String? _email(String s) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s) ? null : 'Enter a valid email';
  String? _phone(String s) => s.replaceAll(RegExp(r'\D'), '').length >= 10 ? null : 'At least 10 digits';
  String? _pin(String s) => RegExp(r'^\d{6}$').hasMatch(s) ? null : '6 digits';

  Future<void> _pickPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 80);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    setState(() => _photo = bytes);
  }

  Future<void> _pickDob() async {
    final existing = DateTime.tryParse(v('dob'));
    final d = await showDatePicker(
      context: context,
      initialDate: existing ?? DateTime(1985),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
    );
    if (d != null) setState(() => c('dob').text = DateFormat('yyyy-MM-dd').format(d));
  }

  // ---- steps ----

  Widget _about() {
    ImageProvider? img = _photo != null
        ? MemoryImage(_photo!)
        : (_photoUrl != null && _photoUrl!.isNotEmpty ? NetworkImage(_photoUrl!) : null);
    return Column(children: [
      Center(
        child: GestureDetector(
          onTap: _pickPhoto,
          child: Stack(alignment: Alignment.bottomRight, children: [
            CircleAvatar(
              radius: 54,
              backgroundColor: turmeric.withValues(alpha: .2),
              backgroundImage: img,
              child: img == null ? const Icon(Icons.person_outline, size: 46, color: paddy) : null,
            ),
            const CircleAvatar(radius: 16, backgroundColor: paddy, child: Icon(Icons.camera_alt, size: 16, color: Colors.white)),
          ]),
        ),
      ),
      const SizedBox(height: 6),
      TextButton(onPressed: _pickPhoto, child: Text(img == null ? 'Add a profile photo' : 'Change photo')),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        initialValue: _title,
        decoration: const InputDecoration(labelText: 'Title'),
        items: _titles.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
        onChanged: (x) => setState(() => _title = x ?? _title),
      ),
      const SizedBox(height: 14),
      f('first_name', 'First name', req: true),
      f('second_name', 'Second name'),
      f('surname', 'Surname (or gotra)', req: true),
      f('father_name', 'Father’s name'),
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: c('dob'),
          readOnly: true,
          onTap: _pickDob,
          decoration: const InputDecoration(labelText: 'Date of birth', suffixIcon: Icon(Icons.calendar_today_outlined)),
        ),
      ),
    ]);
  }

  Widget _work() => Column(children: [
        f('profession', 'Profession'),
        f('designation', 'Designation'),
        f('org_name', 'Department, organisation or company'),
        f('ministry', 'Ministry'),
      ]);

  Widget _contact() => Column(children: [
        f('email', 'Email', kb: TextInputType.emailAddress, check: _email),
        f('email2', 'Second email', kb: TextInputType.emailAddress, check: _email),
        pair(f('mob1', 'Mobile 1', req: true, kb: TextInputType.phone, max: 15, check: _phone),
            f('mob2', 'Mobile 2', kb: TextInputType.phone, max: 15, check: _phone)),
        pair(f('tel_off', 'Phone (office)', kb: TextInputType.phone), f('tel_res', 'Phone (home)', kb: TextInputType.phone)),
      ]);

  Widget _addresses() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Office'),
        f('off_address', 'Address', lines: 2),
        pair(f('off_city', 'City'), f('off_state', 'State')),
        f('off_pin', 'Pin code', kb: TextInputType.number, max: 6, check: _pin),
        heading('Residence'),
        f('res_address', 'Address', lines: 2),
        pair(f('res_city', 'City'), f('res_state', 'State')),
        f('res_pin', 'Pin code', kb: TextInputType.number, max: 6, check: _pin),
        heading('Permanent'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Same as residence'),
          value: _sameAddr,
          onChanged: (x) => setState(() => _sameAddr = x),
        ),
        if (!_sameAddr) ...[
          f('perm_address', 'Address', lines: 2),
          pair(f('perm_city', 'City'), f('perm_state', 'State')),
        ],
      ]);

  Widget _family() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Add spouse details'),
          value: _hasSpouse,
          onChanged: (x) => setState(() => _hasSpouse = x),
        ),
        if (_hasSpouse) ...[
          f('sp_name', 'Spouse’s name', req: true),
          pair(f('sp_profession', 'Profession'), f('sp_mob', 'Mobile', kb: TextInputType.phone, check: _phone)),
        ],
        heading('Children'),
        if (_children.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('No children added.', style: TextStyle(color: soil.withValues(alpha: .6))),
          ),
        for (var i = 0; i < _children.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _children[i]['name'],
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: 'Child ${i + 1} name'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: _children[i]['age'],
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Age'),
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _children.removeAt(i)),
              ),
            ]),
          ),
        OutlinedButton.icon(
          onPressed: () => setState(() => _children.add({'name': TextEditingController(), 'age': TextEditingController()})),
          icon: const Icon(Icons.add),
          label: const Text('Add a child'),
        ),
      ]);

  Widget _review() {
    Widget line(String a, String b) => b.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 118, child: Text(a, style: TextStyle(color: soil.withValues(alpha: .6)))),
              Expanded(child: Text(b, style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
          );
    String join(List<String> l) => l.where((e) => e.isNotEmpty).join(', ');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: soil.withValues(alpha: .1))),
      child: Column(children: [
        line('Name', '$_title ${v('first_name')} ${v('second_name')} ${v('surname')}'.replaceAll(RegExp(' +'), ' ')),
        line('Father', v('father_name')),
        line('Born', v('dob')),
        line('Work', join([v('designation'), v('profession')])),
        line('Organisation', join([v('org_name'), v('ministry')])),
        line('Mobile', join([v('mob1'), v('mob2')])),
        line('Email', join([v('email'), v('email2')])),
        line('Residence', join([v('res_address'), v('res_city'), v('res_state'), v('res_pin')])),
        line('Spouse', _hasSpouse ? v('sp_name') : ''),
        line('Children', join(_children.map((m) => m['name']!.text.trim()).toList())),
      ]),
    );
  }

  // ---- saving ----

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final uid = widget.targetId ?? sb.auth.currentUser!.id;
      String? url = _photoUrl;
      if (_photo != null) {
        await sb.storage.from('avatars').uploadBinary('$uid.jpg', _photo!,
            fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
        url = '${sb.storage.from('avatars').getPublicUrl('$uid.jpg')}?v=${DateTime.now().millisecondsSinceEpoch}';
      }
      String? n(String k) => v(k).isEmpty ? null : v(k);
      final p = _sameAddr ? 'res' : 'perm';
      final data = <String, dynamic>{
        'id': uid,
        'title': _title,
        'first_name': v('first_name'),
        'second_name': n('second_name'),
        'surname': v('surname'),
        'email': n('email'),
        'email2': n('email2'),
        'profession': n('profession'),
        'designation': n('designation'),
        'org_name': n('org_name'),
        'ministry': n('ministry'),
        'off_address': n('off_address'), 'off_city': n('off_city'), 'off_state': n('off_state'), 'off_pin': n('off_pin'),
        'res_address': n('res_address'), 'res_city': n('res_city'), 'res_state': n('res_state'), 'res_pin': n('res_pin'),
        'perm_address': n('${p}_address'), 'perm_city': n('${p}_city'), 'perm_state': n('${p}_state'),
        'tel_off': n('tel_off'), 'tel_res': n('tel_res'),
        'mob1': v('mob1'), 'mob2': n('mob2'),
        'father_name': n('father_name'),
        'dob': n('dob'),
        'spouse': _hasSpouse && v('sp_name').isNotEmpty
            ? {'name': v('sp_name'), 'profession': v('sp_profession'), 'mobile': v('sp_mob')}
            : null,
        'children': _children
            .where((m) => m['name']!.text.trim().isNotEmpty)
            .map((m) => {'name': m['name']!.text.trim(), 'age': m['age']!.text.trim()})
            .toList(),
        'photo_url': url,
        'updated_at': DateTime.now().toIso8601String(),
      };
      if (widget.initial != null) {
        data.remove('id');
        await sb.from('profiles').update(data).eq('id', uid);
      } else {
        await sb.from('profiles').upsert(data);
      }
      if (!mounted) return;
      widget.onSaved();
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Couldn’t save your profile: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _next() {
    if (!(_formKey.currentState?.validate() ?? true)) return;
    if (_step == 5) {
      _save();
    } else {
      setState(() => _step++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_about, _work, _contact, _addresses, _family, _review];
    final editing = widget.initial != null;
    return Scaffold(
      appBar: AppBar(
        leading: _step > 0
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _step--))
            : (editing ? IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()) : null),
        title: Text(widget.targetId != null ? 'Editing member, step ${_step + 1} of 6' : 'Step ${_step + 1} of 6', style: TextStyle(fontSize: 14, color: soil.withValues(alpha: .6))),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: LinearProgressIndicator(
                  value: (_step + 1) / 6,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(5),
                  color: turmeric,
                  backgroundColor: paddy.withValues(alpha: .12),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(_step),
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                  child: Form(
                    key: _formKey,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_stepNames[_step], style: Theme.of(context).textTheme.headlineMedium),
                      if (_step == 0 && !editing)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('Takes about three minutes. Your serial number is assigned when you save.',
                              style: GoogleFonts.hind(color: soil.withValues(alpha: .65))),
                        ),
                      const SizedBox(height: 18),
                      pages[_step](),
                    ]),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saving ? null : _next,
                    child: _saving
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(_step == 5 ? 'Save profile' : 'Continue'),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
