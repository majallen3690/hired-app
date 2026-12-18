import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';

import '../../../core/ai/structured.dart';
import '../../../core/config/ai_config.dart';
import '../../../core/storage/app_dir.dart';
import '../domain/match_models.dart';
import '../domain/match_stability.dart';
import 'jd_requirement_cache.dart';

Schema _str({bool nullable = false}) => Schema.string(nullable: nullable);

/// One cache for the app, kept with the rest of the user's data so "Delete my data" removes it too.
final jdCache = JdRequirementCache(locate: () async => File('${(await AppDir.root()).path}/${AppDir.jdCacheFile}'));

/// Results for exact resume and job pairs already scored, so a rerun shows the same number.
final matchCache = MatchResultCache(locate: () async => File('${(await AppDir.root()).path}/${AppDir.matchCacheFile}'));

class ResumeAi {
  const ResumeAi();

  /// Reads the PDF directly (no Storage bucket needed) and returns the structured resume as JSON.
  Future<Map<String, dynamic>> parse(Uint8List pdf) {
    if (pdf.length > AiConfig.maxResumeBytes) throw AiException('That PDF is larger than 8 MB.');
    return _extract(
      system: 'Extract the resume into the schema exactly as written. Copy bullets verbatim. '
          'Use null for anything absent. Never infer or invent.',
      parts: [InlineDataPart('application/pdf', pdf), TextPart('Parse this resume.')],
      requireName: true,
    );
  }

  /// A LinkedIn profile, from its "Save to PDF" export or from pasted text, in the same shape as a resume.
  /// Nothing here is scored; it only adds facts the interviewer and the match can use.
  Future<Map<String, dynamic>> parseLinkedIn({Uint8List? pdf, String? text}) {
    if (pdf == null && (text == null || text.trim().length < 80)) {
      throw AiException('Paste a bit more of your profile, or choose the PDF from LinkedIn.');
    }
    if (pdf != null && pdf.length > AiConfig.maxResumeBytes) throw AiException('That PDF is larger than 8 MB.');
    return _extract(
      system: 'Extract this LinkedIn profile into the schema exactly as written. Map positions to experience, '
          'the Skills list to skills, and Licenses and certifications to certifications. Copy bullets verbatim. '
          'Use null or an empty list for anything absent. Never infer or invent.',
      parts: [
        if (pdf != null) InlineDataPart('application/pdf', pdf) else TextPart('PROFILE TEXT:\n${text!.trim()}'),
        TextPart('Parse this LinkedIn profile.'),
      ],
      requireName: false,
    );
  }

  Future<Map<String, dynamic>> _extract({
    required String system,
    required List<Part> parts,
    required bool requireName,
  }) {
    return generateStructured<Map<String, dynamic>>(
      model: AiConfig.textModel,
      system: system,
      parts: parts,
      schema: Schema.object(
        properties: {
          'name': _str(),
          'skills': Schema.array(items: _str()),
          'education': Schema.array(items: _str()),
          'certifications': Schema.array(items: _str()),
          'experience': Schema.array(
            items: Schema.object(properties: {
              'company': _str(),
              'role': _str(),
              'bullets': Schema.array(items: _str()),
            }),
          ),
          'projects': Schema.array(
            items: Schema.object(properties: {
              'name': _str(),
              'tech': Schema.array(items: _str()),
              'bullets': Schema.array(items: _str()),
            }),
          ),
        },
      ),
      parse: (j) {
        if (requireName && ((j['name'] as String?) ?? '').isEmpty) throw const FormatException('no name');
        return j;
      },
      temperature: 0,
    );
  }

  /// Every string in the parsed resume, flattened, for checking that cited evidence really is there.
  static String _resumeText(Object? node) => switch (node) {
        String s => s,
        List l => l.map(_resumeText).join('\n'),
        Map m => m.values.map(_resumeText).join('\n'),
        _ => '',
      };

  /// What a job asks for, read from the job description alone. Cached per job (see [jdCache]), so every resume and
  /// every rerun is measured against the same list.
  Future<JdRequirements> requirements(String jd, {String model = AiConfig.textModel, bool fallback = true}) {
    return generateStructured<JdRequirements>(
      model: model,
      allowFallback: fallback,
      system: 'List every distinct skill this job description asks for, 8 to 16 items. Each item is a short skill '
          'name of 1 to 4 words in the wording of the job description, such as "Spring Boot", "PostgreSQL" or "CI/CD", '
          'never a whole duty sentence; split a line naming several skills into one item each. No duplicates. '
          'required is true for items under requirements, qualifications or must-have; preferred, nice-to-have, '
          'bonus or plus items are false. role is the job title.',
      parts: [TextPart('JOB DESCRIPTION:\n$jd')],
      schema: Schema.object(properties: {
        'role': _str(),
        'items': Schema.array(items: Schema.object(properties: {'skill': _str(), 'required': Schema.boolean()})),
      }),
      parse: (j) {
        final r = JdRequirements.fromJson(j);
        if (r.items.length < 3) throw const FormatException('too few requirements');
        if (sentenceLike(r)) throw const FormatException('requirements were sentences, not skills');
        return r;
      },
      temperature: 0,
    );
  }

  /// Scores a resume against a job. The same resume and job give back the saved result ([matchCache]); set
  /// [reuse] false to grade afresh (the variance probe and the demo forge, which measure the pipeline itself).
  /// [model] and [cache] are only changed by the variance probe, to compare pipelines without touching the app's cache.
  Future<MatchResult> match(
    Map<String, dynamic> resume,
    String jd, {
    String model = AiConfig.textModel,
    JdRequirementCache? cache,
    bool reuse = true,
    bool fallback = true,
  }) {
    Future<MatchResult> grade() => _grade(resume, jd, model, cache ?? jdCache, fallback);
    return reuse ? matchCache.get(resume, jd, model, grade) : grade();
  }

  Future<MatchResult> _grade(
    Map<String, dynamic> resume,
    String jd,
    String model,
    JdRequirementCache cache,
    bool fallback,
  ) async {
    final asked = await cache.get(jd, () => requirements(jd, model: model, fallback: fallback));
    var used = model;
    final r = await _gradeCall(resume, jd, model, asked, fallback, (m) => used = m);
    if (used == model) return r;
    return MatchResult(
      role: r.role,
      requirements: r.requirements,
      rubric: r.rubric,
      sections: r.sections,
      fixes: r.fixes,
      scoredBy: used,
    );
  }

  Future<MatchResult> _gradeCall(
    Map<String, dynamic> resume,
    String jd,
    String model,
    JdRequirements asked,
    bool fallback,
    void Function(String) onModel,
  ) {
    final list = [for (final a in asked.items) '- ${a.skill}${a.required ? ' (required)' : ''}'].join('\n');
    return generateStructured<MatchResult>(
      model: model,
      system: 'You grade a resume against a fixed list of job requirements. Grade EVERY listed requirement, once, '
          'using its exact wording as skill; add nothing. matched is true only if the resume states it or an exact '
          'synonym. level is how well the resume as a whole answers it even without the word: none, partial or '
          'strong. evidence is ONE verbatim line copied from the resume, or null if there is none. Never invent '
          'evidence. Rubric levels are 1 to 5. relevance: 1 unrelated, 3 some related work, 5 directly does this job. '
          'impact: 1 no results stated, 3 some results without numbers, 5 most bullets have measured results. '
          'ats: 1 unreadable structure, 3 standard sections with gaps, 5 clean standard sections and plain wording. '
          'Give 3 to 5 section notes with evidence, and the 5 highest-value fixes, most important first.',
      parts: [TextPart('RESUME JSON:\n${jsonEncode(resume)}\n\nREQUIREMENTS:\n$list\n\nJOB DESCRIPTION:\n$jd')],
      schema: Schema.object(
        properties: {
          'grades': Schema.array(
            items: Schema.object(
              properties: {
                'skill': _str(),
                'matched': Schema.boolean(),
                'level': Schema.enumString(enumValues: relevanceLevels),
                'evidence': _str(nullable: true),
              },
            ),
          ),
          'rubric': Schema.object(properties: {
            'relevance': Schema.integer(),
            'impact': Schema.integer(),
            'ats': Schema.integer(),
          }),
          'sections': Schema.array(
            items: Schema.object(
              properties: {'section': _str(), 'note': _str(), 'evidence': _str(nullable: true)},
            ),
          ),
          'fixes': Schema.array(items: _str()),
        },
      ),
      parse: (j) {
        final rubric = j['rubric'] as Map<String, dynamic>;
        final claimed = MatchResult(
          role: asked.role,
          requirements: gradeAgainst(asked.items, (j['grades'] as List).cast<Map<String, dynamic>>()),
          rubric: Rubric(
            relevance: rubricOf(rubric['relevance'] as num),
            impact: rubricOf(rubric['impact'] as num),
            ats: rubricOf(rubric['ats'] as num),
          ),
          sections: [for (final s in j['sections'] as List) SectionFeedback.fromJson(s as Map<String, dynamic>)],
          fixes: [for (final f in j['fixes'] as List) f as String],
        );
        final text = _resumeText(resume);
        final r = withLiteralMatches(claimed.withVerifiedEvidence(text), text);
        if (r.requirements.isEmpty) throw const FormatException('no requirements');
        if (evidenceCollapsed(claimed.requirements, r.requirements)) {
          throw const FormatException('evidence lines were not copied verbatim from the resume');
        }
        return r;
      },
      temperature: 0,
      allowFallback: fallback,
      onModel: onModel,
    );
  }

  /// Three rewrites. A rewrite that contains a number not in the original is rejected in code.
  Future<List<Rewrite>> rewrite(String bullet, String jd) {
    return generateStructured<List<Rewrite>>(
      model: AiConfig.fastModel,
      system: 'Rewrite the resume bullet three different ways. Each: a strong action verb, a quantified result and the '
          'impact. NEVER invent a number. Where a metric is missing write a bracket placeholder like [X%] or '
          '[N users] and list it in placeholders. Use a JD keyword only if the original bullet already states it or '
          'it is a plain synonym of something stated. Never add a technology, tool, domain, employer or scope the '
          'bullet does not mention: the candidate must be able to say every word in an interview.',
      parts: [TextPart('BULLET:\n$bullet\n\nJOB DESCRIPTION:\n$jd')],
      schema: Schema.object(properties: {
        'rewrites': Schema.array(
          items: Schema.object(properties: {'text': _str(), 'placeholders': Schema.array(items: _str())}),
        ),
      }),
      parse: (j) {
        final list = [for (final r in j['rewrites'] as List) Rewrite.fromJson(r as Map<String, dynamic>)];
        if (list.length < 3) throw const FormatException('fewer than 3 rewrites');
        if (list.any((r) => inventsNumbers(bullet, r.text))) throw const FormatException('invented a number');
        return list.take(3).toList();
      },
    );
  }
}
