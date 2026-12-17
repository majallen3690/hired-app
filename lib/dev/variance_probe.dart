import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../core/ai/structured.dart';
import '../core/config/ai_config.dart';
import '../features/interview/data/interview_ai.dart';
import '../features/interview/domain/interview_models.dart';
import '../features/intro/data/intro_ai.dart';
import '../features/resume/data/jd_requirement_cache.dart';
import '../features/resume/data/resume_ai.dart';
import '../features/resume/domain/match_models.dart';
import 'spread.dart';

/// Run with `--dart-define=VARIANCE_PROBE=true`. Scores the same input many times through the app's real pipelines
/// and writes how far the numbers move to `variance_<label>.json` in the app's external files folder.
///
/// Optional defines:
///   VARIANCE_LABEL  name of the report file (default `baseline`)
///   VARIANCE_RUNS   runs per check (default 10)
///   VARIANCE_ONLY   comma-separated checks to run: match, legacy, naive1, naive0, interview, intro (default all)
///   VARIANCE_MODEL  model for match, legacy and naive (default the app's text model)
///
/// `legacy` is the match as it was before the requirement list was fixed (one call that also writes the list), kept
/// here so the two can be compared on the same model on the same day.
/// `naive1` and `naive0` are the comparison: the same resume and job sent to the same model with a one-line prompt
/// and no pipeline, at temperature 1 (the API default, close to pasting it into a chat app) and at 0.
const varianceProbe = bool.fromEnvironment('VARIANCE_PROBE');
const _label = String.fromEnvironment('VARIANCE_LABEL', defaultValue: 'baseline');
const _runs = int.fromEnvironment('VARIANCE_RUNS', defaultValue: 10);
const _only = String.fromEnvironment('VARIANCE_ONLY');
const _model = String.fromEnvironment('VARIANCE_MODEL', defaultValue: AiConfig.textModel);

void _log(String m) => debugPrint('VARIANCE $m');

bool _wanted(String check) => _only.isEmpty || _only.split(',').map((s) => s.trim()).contains(check);

Future<T> _patient<T>(String what, Future<T> Function() call) async {
  for (var attempt = 1;; attempt++) {
    try {
      return await call();
    } on AiException catch (e) {
      if (attempt >= 6) rethrow;
      _log('$what failed (${e.message}), waiting before attempt ${attempt + 1}');
      await Future<void>.delayed(const Duration(seconds: 30));
    }
  }
}

String _flatten(Object? node) => switch (node) {
      String s => s,
      List l => l.map(_flatten).join('\n'),
      Map m => m.values.map(_flatten).join('\n'),
      _ => '',
    };

Future<int> _naiveScore(Map<String, dynamic> resume, String jd, double temperature) => generateStructured<int>(
      model: _model,
      system: 'You are a helpful assistant.',
      parts: [
        TextPart('Here is my resume and a job description. How well does my resume match this job? '
            'Give a score from 0 to 100.\n\nRESUME:\n${_flatten(resume)}\n\nJOB DESCRIPTION:\n$jd'),
      ],
      schema: Schema.object(properties: {'score': Schema.integer(), 'reason': Schema.string()}),
      parse: (j) => (j['score'] as num).round().clamp(0, 100),
      temperature: temperature,
    );

/// The match before the fix, word for word: the model writes its own requirement list on every call.
Future<MatchResult> _legacyMatch(Map<String, dynamic> resume, String jd) {
  Schema str({bool nullable = false}) => Schema.string(nullable: nullable);
  return generateStructured<MatchResult>(
    model: _model,
    system: 'You grade a resume against a job description. List every distinct skill or requirement the JD asks for '
        '(8 to 16 items, required vs preferred). For each: matched is true only if the resume states it or an exact '
        'synonym; relevance is 0 to 1 for how well the resume as a whole answers it even without the word; evidence '
        'is ONE verbatim line copied from the resume, or null if there is none. Never invent evidence. '
        'Rubric scores are 0 to 100: relevance to the role, impact (are results quantified), ATS formatting. '
        'Give 3 to 5 section notes with evidence, and the 5 highest-value fixes, most important first.',
    parts: [TextPart('RESUME JSON:\n${jsonEncode(resume)}\n\nJOB DESCRIPTION:\n$jd')],
    schema: Schema.object(properties: {
      'role': str(),
      'requirements': Schema.array(
        items: Schema.object(properties: {
          'skill': str(),
          'required': Schema.boolean(),
          'matched': Schema.boolean(),
          'relevance': Schema.number(),
          'evidence': str(nullable: true),
        }),
      ),
      'rubric': Schema.object(
          properties: {'relevance': Schema.integer(), 'impact': Schema.integer(), 'ats': Schema.integer()}),
      'sections': Schema.array(
        items: Schema.object(properties: {'section': str(), 'note': str(), 'evidence': str(nullable: true)}),
      ),
      'fixes': Schema.array(items: str()),
    }),
    parse: (j) => MatchResult.fromJson(j).withVerifiedEvidence(_flatten(resume)),
    temperature: 0,
  );
}

Map<String, dynamic> _matchRow(MatchResult r) => {
      'overall': r.overall,
      'keyword': r.keywordScore,
      'semantic': r.semanticScore,
      'rubric': r.rubricScore,
      'requirements': r.requirements.length,
      'required': r.requirements.where((q) => q.required).length,
      'matched': r.matchedSkills.length,
      // Which skills flipped between runs is what to fix next; the summary skips this field because it is text.
      'matchedSkills': [for (final q in r.matchedSkills) q.skill],
    };

Future<void> runVarianceProbe() async {
  try {
    final dir = await getExternalStorageDirectory();
    if (dir == null) throw StateError('no external storage');
    final file = File('${dir.path}/variance_$_label.json');
    // A rerun continues where an earlier one stopped, so a rate limit never costs finished runs.
    final out = file.existsSync()
        ? jsonDecode(await file.readAsString()) as Map<String, dynamic>
        : <String, dynamic>{};
    final raw = (out['raw'] as Map<String, dynamic>?) ?? {};
    out['raw'] = raw;
    out['label'] = _label;
    out['model'] = _model;
    Future<void> save() => file.writeAsString(const JsonEncoder.withIndent(' ').convert(out), flush: true);

    final resumes = jsonDecode(await rootBundle.loadString('assets/demo/resumes.json')) as Map<String, dynamic>;
    final resume = resumes['v2'] as Map<String, dynamic>;
    final jd = await rootBundle.loadString('assets/demo/jds/razorpay.txt');

    Future<void> repeat(String check, Future<Map<String, dynamic>> Function() once) async {
      if (!_wanted(check)) return;
      final list = ((raw[check] as List?) ?? []).cast<Map<String, dynamic>>().toList();
      raw[check] = list;
      while (list.length < _runs) {
        final i = list.length + 1;
        final r = await _patient('$check run $i', once);
        list.add(r);
        await save();
        _log('$check $i/$_runs -> $r');
      }
    }

    // Its own cache, so a probe on another model never changes the list the app itself uses.
    final cache = JdRequirementCache.file(File('${dir.path}/probe_jd_cache_$_label.json'));
    await repeat('match', () async => _matchRow(await const ResumeAi().match(resume, jd, model: _model, cache: cache, reuse: false, fallback: false)));
    await repeat('legacy', () async => _matchRow(await _legacyMatch(resume, jd)));
    await repeat('naive1', () async => {'overall': await _naiveScore(resume, jd, 1)});
    await repeat('naive0', () async => {'overall': await _naiveScore(resume, jd, 0)});

    final sessions = jsonDecode(await rootBundle.loadString('assets/demo/sessions.json')) as List;
    final s2 = sessions.cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == 'demo-s2');
    final turns = [
      for (final t in s2['turns'] as List)
        TranscriptTurn(
          speaker: t['speaker'] == 'candidate' ? Speaker.candidate : Speaker.interviewer,
          text: t['text'] as String,
          startMs: t['startMs'] as int,
          endMs: t['endMs'] as int,
        ),
    ];
    await repeat('interview', () async {
      final e = await const InterviewAi().evaluate(
        config: InterviewConfig.fromJson(s2['config'] as Map<String, dynamic>),
        resume: resume,
        turns: turns,
      );
      return {'overall': e.interviewScore, 'questions': e.questions.length};
    });

    // The intro is rated from the transcript the forge already made, so only the rating is repeated.
    final fixtures = jsonDecode(await rootBundle.loadString('assets/demo/fixtures.json')) as Map<String, dynamic>;
    final transcript = ((fixtures['intros'] as Map)['demo-i1'] as Map)['transcript'] as String;
    final intros = jsonDecode(await rootBundle.loadString('assets/demo/intros.json')) as List;
    final target = (intros.cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == 'demo-i1'))['target'] as String;
    await repeat('intro', () async {
      final e = await const IntroAi().evaluate(transcript: transcript, target: target, resume: resumes['v1'] as Map<String, dynamic>);
      return {'overall': e.contentScore};
    });

    // Summary: the spread of every number each check recorded.
    out['summary'] = {
      for (final MapEntry(:key, :value) in raw.entries)
        key: {
          for (final MapEntry(key: field, value: sample) in ((value as List).first as Map<String, dynamic>).entries)
            if (sample is num) field: Spread.of([for (final run in value) (run as Map)[field] as num]).toJson(),
        },
    };
    await save();
    _log('DONE ${file.path}');
  } catch (e, st) {
    _log('FAILED $e\n$st');
  }
}
