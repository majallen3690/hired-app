import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/structured.dart';
import 'data/resume_ai.dart';
import 'domain/compare_models.dart';
import 'resume_flow.dart';

class CompareState {
  const CompareState({this.entries = const [], this.running = false, this.error});
  final List<CompareEntry> entries;
  final bool running;
  final String? error;
}

/// Matches the one resume against up to three job descriptions at once, so they can be ranked side by side.
class CompareNotifier extends Notifier<CompareState> {
  final _ai = const ResumeAi();

  @override
  CompareState build() => const CompareState();

  void reset() => state = const CompareState();

  Future<void> run(List<String> rawJds) async {
    final jds = usableJds(rawJds);
    if (jds.length < 2 || state.running) return;
    state = CompareState(entries: [for (final j in jds) CompareEntry(jd: j, status: CompareStatus.running)], running: true);
    Map<String, dynamic>? resume;
    try {
      resume = await ref.read(resumeFlowProvider.notifier).ensureResume();
    } on AiException catch (e) {
      state = CompareState(error: e.message);
      return;
    }
    if (resume == null) {
      state = const CompareState(error: 'Add your resume first.');
      return;
    }
    final base = resume;
    await Future.wait([
      for (var i = 0; i < jds.length; i++)
        () async {
          try {
            final r = await _ai.match(base, jds[i]);
            _set(i, (e) => e.copyWith(status: CompareStatus.done, result: r));
          } on AiException catch (e) {
            _set(i, (x) => x.copyWith(status: CompareStatus.failed, error: e.message));
          }
        }(),
    ]);
    state = CompareState(entries: state.entries);
  }

  void _set(int i, CompareEntry Function(CompareEntry) f) {
    final next = [...state.entries];
    next[i] = f(next[i]);
    state = CompareState(entries: next, running: true);
  }
}

final compareProvider = NotifierProvider<CompareNotifier, CompareState>(CompareNotifier.new);
