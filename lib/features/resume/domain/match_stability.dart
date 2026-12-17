// What keeps a resume match from moving when nothing changed.
//
// Scoring the same resume against the same job used to swing by 20 points. Temperature was already 0; the swing came
// from the model writing a new list of 8 to 16 requirements on every run, so the keyword score was a share of a
// different total each time, and from free-form decimals and 0-100 rubric numbers that drift. Now the job's list is
// read once and cached (see `JdRequirementCache`), the resume is graded against exactly that list, and every
// judgement is one of a few fixed levels.

import 'match_models.dart';

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// A stable key for a job description: the same text pasted with different spacing or case is the same job.
/// FNV-1a over the normalised text, because `String.hashCode` changes between runs.
String jdKey(String jd) {
  var h = 0x811c9dc5;
  for (final unit in _norm(jd).codeUnits) {
    h = ((h ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

const relevanceLevels = ['none', 'partial', 'strong'];

double relevanceOf(String level) => switch (level) {
      'none' => 0,
      'partial' => 0.5,
      'strong' => 1,
      _ => throw FormatException('unknown relevance level $level'),
    };

/// A 1 to 5 rubric level as 0 to 100.
int rubricOf(num level) => ((level.round().clamp(1, 5) - 1) * 25).toInt();

class JdRequirement {
  const JdRequirement({required this.skill, required this.required});
  final String skill;
  final bool required;

  Map<String, dynamic> toJson() => {'skill': skill, 'required': required};
}

/// What a job asks for, read from the job description alone, so it does not depend on whose resume is scored.
class JdRequirements {
  const JdRequirements({required this.role, required this.items});
  final String role;
  final List<JdRequirement> items;

  factory JdRequirements.fromJson(Map<String, dynamic> j) {
    final seen = <String>{};
    final items = <JdRequirement>[];
    for (final raw in j['items'] as List) {
      final m = raw as Map;
      final skill = (m['skill'] as String).trim();
      if (skill.isEmpty || !seen.add(_norm(skill))) continue;
      items.add(JdRequirement(skill: skill, required: m['required'] as bool));
    }
    return JdRequirements(role: j['role'] as String, items: items);
  }

  Map<String, dynamic> toJson() => {'role': role, 'items': [for (final i in items) i.toJson()]};
}

/// True when the list reads like copied JD sentences rather than skills. On flash the list came back as 12 whole
/// duties ("Design and build RESTful microservices in Java and Spring Boot"); nothing in a resume states a whole duty,
/// so almost every item graded unmatched and the demo resumes scored 36 to 44. A malformed list, retried.
bool sentenceLike(JdRequirements r) {
  const maxWords = 6;
  final long = r.items.where((i) => i.skill.split(RegExp(r'\s+')).length > maxWords).length;
  return long * 2 > r.items.length;
}

/// True when most of the matches the model claimed lost their evidence to the verbatim check. A run on the probe
/// scored 32 with every match gone, between runs of 48 to 51: the model had written its evidence lines in its own
/// words. That is a malformed answer to retry, not a fact about the resume. One or two lost lines are normal.
bool evidenceCollapsed(List<Requirement> claimed, List<Requirement> verified) {
  final asked = claimed.where((r) => r.matched).length;
  if (asked < 3) return false;
  return verified.where((r) => r.matched).length * 2 < asked;
}

/// The model's grades, matched back to the asked list by skill name. The asked list decides the order, the count and
/// which items are required; a skipped item is an error, so the list a score is measured against can never shrink.
List<Requirement> gradeAgainst(List<JdRequirement> asked, List<Map<String, dynamic>> graded) {
  // The prompt marks required items "Skill (required)" and the model often copies the marker back.
  String key(String s) => _norm(s).replaceAll(RegExp(r'\s*\(required\)$'), '');
  final byName = {for (final g in graded) key('${g['skill']}'): g};
  return [
    for (final a in asked)
      () {
        final g = byName[key(a.skill)];
        if (g == null) throw FormatException('no grade for ${a.skill}');
        return Requirement(
          skill: a.skill,
          required: a.required,
          matched: g['matched'] as bool,
          relevance: relevanceOf(g['level'] as String),
          evidence: g['evidence'] as String?,
        );
      }(),
  ];
}
