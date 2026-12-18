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

// Common resume spellings of the same skill. The model saw "OOP" and "Git" in one run and missed them in the next,
// so whether a named skill counts is decided here, the same way every time.
const _aliases = <String, List<String>>{
  'object oriented design': ['oop', 'ooad', 'oops', 'object oriented'],
  'object oriented programming': ['oop', 'oops', 'object oriented'],
  'oop': ['object oriented', 'oops'],
  'data structures': ['dsa'],
  'algorithms': ['dsa'],
  'version control': ['git', 'github', 'gitlab'],
  'git': ['github', 'gitlab'],
  'rest apis': ['rest', 'restful', 'rest api'],
  'rest api': ['rest', 'restful', 'rest apis'],
  'javascript': ['js'],
  'typescript': ['ts'],
  'machine learning': ['ml'],
  'continuous integration': ['ci/cd', 'ci cd'],
  'ci/cd': ['ci cd', 'github actions', 'jenkins'],
  'node.js': ['nodejs', 'node'],
  'postgresql': ['postgres'],
};

String _words(String s) => ' ${s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9+#/.]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim()} ';

/// The resume line that names [skill] (or a common spelling of it) as a whole word, or null.
String? literalEvidence(String skill, String resumeText) {
  final base = _words(skill.replaceAll(RegExp(r'\s*\(required\)\s*$'), '')).trim();
  final names = {base, ...?_aliases[base]};
  for (final line in resumeText.split('\n')) {
    final w = _words(line);
    for (final n in names) {
      if (n.isNotEmpty && w.contains(' $n ')) return line.trim();
    }
  }
  return null;
}

/// [r] with every requirement the resume literally names counted as matched, whatever the model said.
MatchResult withLiteralMatches(MatchResult r, String resumeText) => MatchResult(
      role: r.role,
      requirements: [
        for (final q in r.requirements)
          () {
            if (q.matched) return q;
            final ev = literalEvidence(q.skill, resumeText);
            if (ev == null) return q;
            return Requirement(
              skill: q.skill,
              required: q.required,
              matched: true,
              relevance: q.relevance < relevanceOf('partial') ? relevanceOf('partial') : q.relevance,
              evidence: ev,
            );
          }(),
      ],
      rubric: r.rubric,
      sections: r.sections,
      fixes: r.fixes,
      scoredBy: r.scoredBy,
    );
