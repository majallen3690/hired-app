/// Folds a second parsed profile (a LinkedIn export) into the resume, so the interviewer and the match see both.
///
/// The resume stays the source of truth: its name, its wording and its bullets are never replaced. Only things the
/// resume does not already have are added, and adding the same profile again changes nothing.
class ProfileMerge {
  const ProfileMerge({
    required this.merged,
    required this.addedSkills,
    required this.addedRoles,
    required this.addedProjects,
    required this.addedOther,
  });

  final Map<String, dynamic> merged;
  final int addedSkills;
  final int addedRoles;
  final int addedProjects;

  /// Education and certification lines.
  final int addedOther;

  bool get isEmpty => addedSkills + addedRoles + addedProjects + addedOther == 0;

  String get summary {
    String n(int count, String one, [String? many]) => '$count ${count == 1 ? one : (many ?? '${one}s')}';
    final parts = [
      if (addedSkills > 0) n(addedSkills, 'skill'),
      if (addedRoles > 0) n(addedRoles, 'role'),
      if (addedProjects > 0) n(addedProjects, 'project'),
      if (addedOther > 0) n(addedOther, 'other detail'),
    ];
    if (parts.isEmpty) return 'Nothing new beyond your resume';
    final text = parts.length == 1 ? parts.single : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
    return 'Added $text';
  }
}

String _key(Object? s) => '$s'.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

List<String> _strings(Object? v) => [
      for (final s in (v as List? ?? const []))
        if (s != null && '$s'.trim().isNotEmpty) '$s'.trim(),
    ];

/// Appends the strings from [extra] that [base] lacks, ignoring case and spacing. Returns how many were added.
(List<String>, int) _union(Object? base, Object? extra) {
  final out = _strings(base);
  final seen = out.map(_key).toSet();
  var added = 0;
  for (final s in _strings(extra)) {
    if (seen.add(_key(s))) {
      out.add(s);
      added++;
    }
  }
  return (out, added);
}

/// Items keyed by one field (company for roles, name for projects): the base list is kept as is, and an item from
/// [extra] is added only when its key is new.
(List<Map<String, dynamic>>, int) _unionBy(Object? base, Object? extra, String field) {
  List<Map<String, dynamic>> items(Object? v) => [
        for (final m in (v as List? ?? const []))
          if (m is Map) Map<String, dynamic>.from(m),
      ];
  final out = items(base);
  final seen = out.map((m) => _key(m[field])).toSet();
  var added = 0;
  for (final m in items(extra)) {
    final k = _key(m[field]);
    if (k.isNotEmpty && seen.add(k)) {
      out.add(m);
      added++;
    }
  }
  return (out, added);
}

ProfileMerge mergeProfiles(Map<String, dynamic> resume, Map<String, dynamic> extra) {
  final (skills, addedSkills) = _union(resume['skills'], extra['skills']);
  final (education, addedEdu) = _union(resume['education'], extra['education']);
  final (certs, addedCerts) = _union(resume['certifications'], extra['certifications']);
  final (experience, addedRoles) = _unionBy(resume['experience'], extra['experience'], 'company');
  final (projects, addedProjects) = _unionBy(resume['projects'], extra['projects'], 'name');
  final ownName = '${resume['name'] ?? ''}'.trim();
  return ProfileMerge(
    merged: {
      ...resume,
      'name': ownName.isNotEmpty ? ownName : '${extra['name'] ?? ''}'.trim(),
      'skills': skills,
      'education': education,
      'certifications': certs,
      'experience': experience,
      'projects': projects,
    },
    addedSkills: addedSkills,
    addedRoles: addedRoles,
    addedProjects: addedProjects,
    addedOther: addedEdu + addedCerts,
  );
}
