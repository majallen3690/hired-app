import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../../../core/ai/structured.dart';
import '../../../core/boot.dart';
import '../../../core/config/ai_config.dart';
import '../domain/company_brief.dart';

/// Company Mode: a short brief built with Google Search grounding, so the interviewer can ask about the company
/// and the app can show where the facts came from.
class CompanyBriefAi {
  const CompanyBriefAi();

  static const _format = 'answer in exactly three lines, each starting with its label and nothing else around them:\n'
      'WHAT THEY DO: one sentence.\n'
      'INTERVIEW STYLE: one sentence on the usual rounds and what they test for the given role.\n'
      'RECENT: one sentence on recent news or products, only if you found it, otherwise omit this line.\n'
      'Be factual. Never invent anything you did not find.';

  /// Tries the web-grounded brief first. If the free tier refuses the search tool, it falls back to a plain answer
  /// from the model's own knowledge, which the app labels "No sources found" and shows without any news line.
  Future<CompanyBrief> fetch(String company, String role) async {
    await firebaseReady;
    try {
      return await _ask(company, role, grounded: true);
    } on FirebaseAIException catch (e) {
      debugPrint('Grounded company brief failed, trying without search: ${e.message}');
      try {
        return await _ask(company, role, grounded: false);
      } on FirebaseAIException catch (e2) {
        debugPrint('Company brief failed: ${e2.message}');
        throw AiException(friendlyAiMessage(e2.message));
      }
    }
  }

  Future<CompanyBrief> _ask(String company, String role, {required bool grounded}) async {
    final model = FirebaseAI.googleAI().generativeModel(
      model: grounded ? AiConfig.textModel : AiConfig.fastModel,
      tools: grounded ? [Tool.googleSearch()] : null,
      systemInstruction: Content.system(
        'You prepare a short interview briefing about a company for a student. '
        '${grounded ? 'Search the web, then ' : 'Use only what you reliably know, then '}$_format',
      ),
      generationConfig: GenerationConfig(temperature: 0.2),
    );
    final res = await model.generateContent([Content.text('Company: $company\nRole: $role')]);
    final seen = <String>{};
    final sources = <BriefSource>[];
    final chunks = res.candidates.isEmpty ? null : res.candidates.first.groundingMetadata?.groundingChunks;
    for (final c in chunks ?? const []) {
      final uri = c.web?.uri;
      if (uri == null || !seen.add(uri)) continue;
      final title = (c.web?.title?.trim().isNotEmpty ?? false) ? c.web!.title!.trim() : (c.web?.domain ?? uri);
      sources.add(BriefSource(title: title, uri: uri));
      if (sources.length == 4) break;
    }
    final brief = parseBrief(company, res.text ?? '', sources);
    if (brief == null) throw AiException('Could not find a reliable brief for $company.');
    return brief;
  }
}
