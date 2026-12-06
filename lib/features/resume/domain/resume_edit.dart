// Cleaning a hand-edited resume before it is saved.

List<String> _strings(Object? v) => [
      for (final s in (v as List? ?? const []))
        if ('$s'.trim().isNotEmpty) '$s'.trim(),
    ];

/// "Flutter, Firebase, Python" typed on one line, as a list.
List<String> splitTech(String line) => [
      for (final t in line.split(','))
        if (t.trim().isNotEmpty) t.trim(),
    ];

List<Map<String, dynamic>> _items(Object? v, String titleKey, String? subKey) {
  final out = <Map<String, dynamic>>[];
  for (final raw in (v as List? ?? const [])) {
    if (raw is! Map) continue;
    final title = '${raw[titleKey] ?? ''}'.trim();
    final bullets = _strings(raw['bullets']);
    final sub = subKey == null
        ? null
        : (raw[subKey] is List ? _strings(raw[subKey]) : (('${raw[subKey] ?? ''}').trim().isEmpty ? null : '${raw[subKey]}'.trim()));
    final hasSub = sub is List ? sub.isNotEmpty : sub != null;
    // An item with no title, no detail and no bullets is an empty row left behind while editing.
    if (title.isEmpty && bullets.isEmpty && !hasSub) continue;
    out.add({...Map<String, dynamic>.from(raw), titleKey: title, 'bullets': bullets, if (subKey != null) subKey: sub ?? (subKey == 'tech' ? <String>[] : '')});
  }
  return out;
}

/// The resume with every blank line and empty row removed and all text trimmed. Other keys are kept as they were.
Map<String, dynamic> cleanResume(Map<String, dynamic> r) => {
      ...r,
      'name': '${r['name'] ?? ''}'.trim(),
      'skills': _strings(r['skills']),
      'education': _strings(r['education']),
      'certifications': _strings(r['certifications']),
      'experience': _items(r['experience'], 'company', 'role'),
      'projects': [
        for (final p in _items(r['projects'], 'name', 'tech')) {...p, 'tech': p['tech'] is List ? p['tech'] : splitTech('${p['tech']}')},
      ],
    };

bool isSavable(Map<String, dynamic> cleaned) => '${cleaned['name'] ?? ''}'.trim().isNotEmpty;
