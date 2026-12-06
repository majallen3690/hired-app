import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/ai/structured.dart';
import '../../core/storage/app_dir.dart';
import '../home/scores_provider.dart';
import 'data/resume_ai.dart';
import 'domain/match_models.dart';
import 'domain/resume_edit.dart';
import 'domain/resume_export.dart';
import 'data/resume_pdf.dart';
import 'domain/profile_merge.dart';

enum FlowStage { idle, reading, comparing, writing, done, failed }

class ResumeFlow {
  const ResumeFlow({
    this.stage = FlowStage.idle,
    this.pdfName,
    this.pdf,
    this.jd = '',
    this.resume,
    this.match,
    this.error,
    this.targetRole,
    this.linkedin,
    this.linkedinNote,
    this.linkedinBusy = false,
    this.linkedinError,
  });

  final FlowStage stage;
  final String? pdfName;
  final Uint8List? pdf;
  final String jd;
  final Map<String, dynamic>? resume;
  final MatchResult? match;
  final String? error;

  /// The role from the last match, kept so a mock interview can start from it.
  final String? targetRole;

  /// A parsed LinkedIn profile, waiting to be folded into the resume at the next match when no resume is parsed yet.
  final Map<String, dynamic>? linkedin;

  /// What the LinkedIn profile added, in words, once it has been merged.
  final String? linkedinNote;
  final bool linkedinBusy;
  final String? linkedinError;

  /// The parsed resume is saved on the device, so a new match can run without choosing the PDF again.
  bool get canRun => (pdf != null || resume != null) && jd.trim().length >= 40;

  ResumeFlow copyWith({
    FlowStage? stage,
    String? pdfName,
    Uint8List? pdf,
    String? jd,
    Map<String, dynamic>? resume,
    MatchResult? match,
    String? error,
    String? targetRole,
    Map<String, dynamic>? linkedin,
    String? linkedinNote,
    bool? linkedinBusy,
    String? linkedinError,
    bool clearError = false,
    bool clearLinkedinError = false,
  }) =>
      ResumeFlow(
        stage: stage ?? this.stage,
        pdfName: pdfName ?? this.pdfName,
        pdf: pdf ?? this.pdf,
        jd: jd ?? this.jd,
        resume: resume ?? this.resume,
        match: match ?? this.match,
        error: clearError ? null : (error ?? this.error),
        targetRole: targetRole ?? this.targetRole,
        linkedin: linkedin ?? this.linkedin,
        linkedinNote: linkedinNote ?? this.linkedinNote,
        linkedinBusy: linkedinBusy ?? this.linkedinBusy,
        linkedinError: clearLinkedinError ? null : (linkedinError ?? this.linkedinError),
      );

  /// Every bullet in the parsed resume, for the tap-to-rewrite list.
  List<String> get bullets {
    final r = resume;
    if (r == null) return const [];
    final out = <String>[];
    for (final key in ['experience', 'projects']) {
      for (final item in (r[key] as List? ?? const [])) {
        out.addAll([for (final b in ((item as Map)['bullets'] as List? ?? const [])) b as String]);
      }
    }
    return out;
  }
}

class ResumeFlowNotifier extends Notifier<ResumeFlow> {
  final _ai = const ResumeAi();

  @override
  ResumeFlow build() {
    _loadSaved();
    return const ResumeFlow();
  }

  Future<File> _savedFile() async => File('${(await AppDir.root()).path}/resume.json');

  /// The parsed resume and role survive a restart, so the interview can start without redoing the match.
  Future<void> _loadSaved() async {
    try {
      final f = await _savedFile();
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (state.resume == null) {
        state = state.copyWith(resume: j['resume'] as Map<String, dynamic>, targetRole: j['role'] as String?);
      }
    } catch (e) {
      debugPrint('Could not read the saved resume: $e');
    }
  }

  Future<void> _saveParsed(Map<String, dynamic> resume, String role) async {
    try {
      await (await _savedFile()).writeAsString(jsonEncode({'resume': resume, 'role': role}), flush: true);
    } catch (e) {
      debugPrint('Could not save the resume: $e');
    }
  }

  Future<void> pickPdf() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
    final f = res?.files.single;
    if (f?.bytes == null) return;
    // A different file invalidates the previous parse.
    state = ResumeFlow(
      pdfName: f!.name,
      pdf: f.bytes,
      jd: state.jd,
      linkedin: state.linkedin,
      linkedinNote: state.linkedinNote,
    );
  }

  void setJd(String v) => state = state.copyWith(jd: v);

  Future<void> run() async {
    if (!state.canRun) return;
    try {
      var resume = state.resume;
      if (resume == null) {
        state = state.copyWith(stage: FlowStage.reading, clearError: true);
        resume = await _ai.parse(state.pdf!);
        final extra = state.linkedin;
        if (extra != null) resume = mergeProfiles(resume, extra).merged;
        state = state.copyWith(resume: resume);
      }
      state = state.copyWith(stage: FlowStage.comparing);
      final matchFuture = _ai.match(resume, state.jd);
      // The third stage label is honest: the fixes come back inside the same response.
      final result = await matchFuture;
      state = state.copyWith(stage: FlowStage.writing);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      state = state.copyWith(stage: FlowStage.done, match: result, targetRole: result.role);
      ref.read(latestScoresProvider.notifier).setResume(result.overall);
      _saveParsed(resume, result.role);
    } on AiException catch (e) {
      state = state.copyWith(stage: FlowStage.failed, error: e.message);
    }
  }

  /// Asks for the file LinkedIn's "Save to PDF" makes, then imports it. Returns null if nothing was chosen.
  Future<bool?> pickLinkedInPdf() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
    final bytes = res?.files.single.bytes;
    if (bytes == null) return null;
    return importLinkedIn(pdf: bytes);
  }

  /// Reads a LinkedIn profile (its "Save to PDF" file, or pasted text) and adds what the resume lacks.
  /// Returns false when it could not be read; the reason is in [ResumeFlow.linkedinError].
  Future<bool> importLinkedIn({Uint8List? pdf, String? text}) async {
    state = state.copyWith(linkedinBusy: true, clearLinkedinError: true);
    try {
      final parsed = await _ai.parseLinkedIn(pdf: pdf, text: text);
      final base = state.resume;
      if (base == null) {
        // No resume parsed yet: hold the profile and fold it in when the resume is read.
        state = state.copyWith(linkedin: parsed, linkedinNote: 'Will be combined with your resume at the next match', linkedinBusy: false);
      } else {
        final m = mergeProfiles(base, parsed);
        state = state.copyWith(
          resume: m.merged,
          linkedin: parsed,
          linkedinNote: m.summary,
          linkedinBusy: false,
        );
        _saveParsed(m.merged, state.targetRole ?? '');
      }
      return true;
    } on AiException catch (e) {
      state = state.copyWith(linkedinBusy: false, linkedinError: e.message);
      return false;
    }
  }

  /// The parsed resume, reading the chosen PDF first if it has not been parsed yet. Null when there is nothing to read.
  Future<Map<String, dynamic>?> ensureResume() async {
    var resume = state.resume;
    if (resume != null || state.pdf == null) return resume;
    resume = await _ai.parse(state.pdf!);
    final extra = state.linkedin;
    if (extra != null) resume = mergeProfiles(resume, extra).merged;
    state = state.copyWith(resume: resume);
    return resume;
  }

  /// Saves a hand-edited resume. Returns false (and changes nothing) if it would have no name.
  bool saveEdited(Map<String, dynamic> edited) {
    final cleaned = cleanResume(edited);
    if (!isSavable(cleaned)) return false;
    state = state.copyWith(resume: cleaned);
    _saveParsed(cleaned, state.targetRole ?? '');
    return true;
  }

  /// Opens a result from the comparison as the full result screen.
  void openResult(MatchResult result, String jd) {
    state = state.copyWith(stage: FlowStage.done, match: result, targetRole: result.role, jd: jd);
    final r = state.resume;
    if (r != null) _saveParsed(r, result.role);
  }

  /// Puts a chosen rewrite into the saved resume, so the exported PDF carries it.
  void useRewrite(String original, String text) {
    final r = state.resume;
    if (r == null) return;
    final updated = replaceBullet(r, original, text);
    state = state.copyWith(resume: updated);
    _saveParsed(updated, state.targetRole ?? '');
  }

  int get placeholders => state.resume == null ? 0 : placeholderCount(state.resume!);

  /// Builds the resume as a PDF and opens the share sheet. Returns false if there is nothing to export.
  Future<bool> exportPdf() async {
    final r = state.resume;
    if (r == null) return false;
    final bytes = await buildResumePdf(r);
    final name = '${r['name'] ?? 'Resume'}'.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    final file = File('${(await getTemporaryDirectory()).path}/${name.isEmpty ? 'Resume' : name}-Resume.pdf');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')]));
    return true;
  }

  Future<List<Rewrite>> rewrite(String bullet) => _ai.rewrite(bullet, state.jd);

  void reset() => state = const ResumeFlow();
}

final resumeFlowProvider = NotifierProvider<ResumeFlowNotifier, ResumeFlow>(ResumeFlowNotifier.new);
