import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/glass.dart';
import '../../resume/resume_flow.dart';
import '../../../core/ai/structured.dart';
import '../data/company_brief_ai.dart';
import '../data/session_store.dart';
import '../domain/company_brief.dart';
import '../domain/interview_models.dart';
import '../interview_controller.dart';
import '../interview_prefill.dart';
import '../../../core/motion/motion.dart';
import '../../../core/storage/app_prefs.dart';
import '../../../core/storage/app_dir.dart';

class InterviewSetupScreen extends ConsumerStatefulWidget {
  const InterviewSetupScreen({super.key});

  @override
  ConsumerState<InterviewSetupScreen> createState() => _State();
}

class _State extends ConsumerState<InterviewSetupScreen> {
  final _role = TextEditingController();
  final _company = TextEditingController();
  var _style = CompanyStyle.product;
  var _round = InterviewRound.technical;
  var _level = Difficulty.real;
  var _lang = InterviewLang.english;
  var _roleFilled = false;
  CompanyBrief? _brief;
  var _briefBusy = false;
  String? _briefError;

  @override
  void initState() {
    super.initState();
    final prefill = ref.read(interviewPrefillProvider);
    if (prefill != null) {
      _role.text = prefill.role;
      _company.text = prefill.company;
      _roleFilled = true;
      // A provider cannot be changed while the widget tree is being built.
      Future.microtask(() => ref.read(interviewPrefillProvider.notifier).clear());
      if (prefill.company.trim().isNotEmpty) Future.microtask(_lookUp);
    } else if (AppPrefs.targetRole.isNotEmpty && !AppDir.demo) {
      _role.text = AppPrefs.targetRole;
      _roleFilled = true;
    }
  }

  @override
  void dispose() {
    _role.dispose();
    _company.dispose();
    super.dispose();
  }

  Future<void> _lookUp() async {
    final company = _company.text.trim();
    if (company.isEmpty || _briefBusy) return;
    setState(() {
      _briefBusy = true;
      _briefError = null;
    });
    try {
      final b = await const CompanyBriefAi().fetch(company, _role.text.trim().isEmpty ? 'a software role' : _role.text.trim());
      if (mounted && _company.text.trim() == company) setState(() => _brief = b);
    } on AiException catch (e) {
      if (mounted) setState(() => _briefError = e.message);
    } finally {
      if (mounted) setState(() => _briefBusy = false);
    }
  }

  Widget _briefCard(HiredPalette c, CompanyBrief b) => Glass(
        padding: const EdgeInsets.all(HiredSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.travel_explore_rounded, size: 18, color: c.signal),
            const SizedBox(width: HiredSpace.sm),
            Expanded(child: Text('About ${b.company}', style: HiredText.body.copyWith(color: c.text, fontWeight: FontWeight.w600))),
            Tag(b.grounded ? 'From the web' : 'No sources found', tone: b.grounded ? TagTone.signal : TagTone.warn),
          ]),
          const SizedBox(height: HiredSpace.sm),
          Text(b.summary, style: HiredText.small.copyWith(color: c.text2)),
          if (b.interviewStyle != null) ...[
            const SizedBox(height: HiredSpace.sm),
            Text('Interviews: ${b.interviewStyle}', style: HiredText.small.copyWith(color: c.text2)),
          ],
          if (b.recent != null) ...[
            const SizedBox(height: HiredSpace.sm),
            Text('Recent: ${b.recent}', style: HiredText.small.copyWith(color: c.text2)),
          ],
          if (b.grounded) ...[
            const SizedBox(height: HiredSpace.sm),
            Text('Sources: ${b.sources.map((s) => s.title).join(' · ')}', style: HiredText.tiny.copyWith(color: c.text3)),
          ],
          const SizedBox(height: HiredSpace.sm),
          Text('The interviewer will use this to ask company-specific questions.', style: HiredText.tiny.copyWith(color: c.text3)),
        ]),
      );

  List<String> _projects(Map<String, dynamic> resume) => [
        for (final p in (resume['projects'] as List? ?? const []))
          if (((p as Map)['name'] as String?)?.isNotEmpty ?? false) p['name'] as String,
      ];

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    final flow = ref.watch(resumeFlowProvider);
    final resume = flow.resume;
    final sessions = ref.watch(sessionsProvider).asData?.value ?? const [];

    if (!_roleFilled && flow.targetRole != null) {
      _role.text = flow.targetRole!;
      _roleFilled = true;
    }

    return SafeArea(
      child: RevealListView(
        padding: const EdgeInsets.fromLTRB(HiredSpace.screen, HiredSpace.md, HiredSpace.screen, 120),
        children: [
          Text.rich(TextSpan(style: HiredText.h1.copyWith(color: c.text), children: [
            const TextSpan(text: 'Set up your '),
            TextSpan(text: 'mock', style: HiredText.h1Em),
          ])),
          const SizedBox(height: HiredSpace.xs),
          Text('A voice interview that asks about your own projects. Earphones help.',
              style: HiredText.body.copyWith(color: c.text2)),
          const SizedBox(height: HiredSpace.xxl),
          if (resume == null) ...[
            Glass(
              onTap: () => context.go('/resume'),
              child: Row(children: [
                Icon(Icons.description_rounded, color: c.ember),
                const SizedBox(width: HiredSpace.md),
                Expanded(
                  child: Text('Your interview is built from your resume. Run a resume match first.',
                      style: HiredText.body.copyWith(color: c.text)),
                ),
                Icon(Icons.arrow_forward_rounded, color: c.text2),
              ]),
            ),
          ] else ...[
            const SectionLabel('Role'),
            const SizedBox(height: HiredSpace.sm),
            _field(c, _role, 'Role, for example SDE-1', Icons.work_outline_rounded),
            const SizedBox(height: HiredSpace.md),
            _field(c, _company, 'Company (optional)', Icons.apartment_rounded, onChanged: (_) {
              if (_brief != null || _briefError != null) {
                setState(() {
                  _brief = null;
                  _briefError = null;
                });
              }
            }),
            ListenableBuilder(
              listenable: _company,
              builder: (context, _) {
                if (_company.text.trim().isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: HiredSpace.sm),
                  child: _briefBusy
                      ? Row(children: [
                          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: HiredSpace.sm),
                          Text('Looking up ${_company.text.trim()}…', style: HiredText.small.copyWith(color: c.text3)),
                        ])
                      : _brief == null
                          ? OutlineAction(
                              label: 'Brief me on ${_company.text.trim()}',
                              icon: Icons.travel_explore_rounded,
                              onPressed: _lookUp,
                            )
                          : const SizedBox.shrink(),
                );
              },
            ),
            if (_briefError != null) ...[
              const SizedBox(height: HiredSpace.sm),
              Text('$_briefError You can still start without it.', style: HiredText.small.copyWith(color: c.bad)),
            ],
            if (_brief != null) ...[
              const SizedBox(height: HiredSpace.md),
              _briefCard(c, _brief!),
            ],
            const SizedBox(height: HiredSpace.xl),
            const SectionLabel('Company style'),
            const SizedBox(height: HiredSpace.sm),
            Segmented<CompanyStyle>(
              options: const {CompanyStyle.product: 'Product', CompanyStyle.service: 'Service', CompanyStyle.startup: 'Startup'},
              value: _style,
              onChanged: (v) => setState(() => _style = v),
            ),
            const SizedBox(height: HiredSpace.xl),
            const SectionLabel('Round'),
            const SizedBox(height: HiredSpace.sm),
            Segmented<InterviewRound>(
              options: const {InterviewRound.hr: 'HR', InterviewRound.technical: 'Technical', InterviewRound.managerial: 'Managerial'},
              value: _round,
              onChanged: (v) => setState(() => _round = v),
            ),
            const SizedBox(height: HiredSpace.xl),
            const SectionLabel('Difficulty'),
            const SizedBox(height: HiredSpace.sm),
            Segmented<Difficulty>(
              options: const {Difficulty.warmup: 'Warm-up', Difficulty.real: 'Real', Difficulty.tough: 'Tough'},
              value: _level,
              onChanged: (v) => setState(() => _level = v),
            ),
            const SizedBox(height: HiredSpace.xl),
            const SectionLabel('Language'),
            const SizedBox(height: HiredSpace.sm),
            Segmented<InterviewLang>(
              options: const {InterviewLang.english: 'English', InterviewLang.hinglish: 'Hinglish'},
              value: _lang,
              onChanged: (v) => setState(() => _lang = v),
            ),
            if (_projects(resume).isNotEmpty) ...[
              const SizedBox(height: HiredSpace.xl),
              Row(children: [
                Icon(Icons.psychology_rounded, size: 18, color: c.signal),
                const SizedBox(width: HiredSpace.sm),
                Text('It will ask about your own projects', style: HiredText.small.copyWith(color: c.text2)),
              ]),
              const SizedBox(height: HiredSpace.sm),
              Wrap(spacing: HiredSpace.sm, runSpacing: HiredSpace.sm, children: [
                for (final p in _projects(resume)) HiredChip(label: p),
              ]),
            ],
            const SizedBox(height: HiredSpace.xxl),
            ListenableBuilder(
              listenable: _role,
              builder: (context, _) => PrimaryButton(
                label: 'Start interview',
                icon: Icons.mic_rounded,
                onPressed: _role.text.trim().length < 2
                    ? null
                    : () {
                        final config = InterviewConfig(
                          role: _role.text.trim(),
                          company: _company.text.trim(),
                          style: _style,
                          round: _round,
                          difficulty: _level,
                          language: _lang,
                        );
                        ref.read(interviewControllerProvider.notifier).start(config, resume, brief: _brief);
                        context.push('/interview/live');
                      },
              ),
            ),
            const SizedBox(height: HiredSpace.sm),
            Center(child: Text('5 questions · about 10 minutes', style: HiredText.tiny.copyWith(color: c.text3))),
          ],
          if (sessions.isNotEmpty) ...[
            const SizedBox(height: 36),
            const SectionLabel('Recent'),
            const SizedBox(height: HiredSpace.sm),
            for (final s in sessions.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: HiredSpace.sm),
                child: Glass(
                  onTap: () => context.push('/interview/report/${s.id}'),
                  padding: const EdgeInsets.symmetric(horizontal: HiredSpace.lg, vertical: 14),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.config.title, style: HiredText.body.copyWith(color: c.text, fontWeight: FontWeight.w500)),
                        Text(_when(s.startedAt), style: HiredText.tiny.copyWith(color: c.text3)),
                      ]),
                    ),
                    if (s.evaluation != null)
                      Text('${s.evaluation!.interviewScore}',
                          style: HiredText.num(26).copyWith(color: c.band(s.evaluation!.interviewScore)))
                    else
                      Tag('Not scored', tone: TagTone.warn),
                  ]),
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _when(DateTime t) {
    final l = t.toLocal();
    final now = DateTime.now();
    final today = l.year == now.year && l.month == now.month && l.day == now.day;
    final hm = '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
    return today ? 'Today, $hm' : '${l.day}/${l.month}, $hm';
  }

  Widget _field(HiredPalette c, TextEditingController ctl, String hint, IconData icon, {ValueChanged<String>? onChanged}) => TextField(
        controller: ctl,
        onChanged: onChanged,
        style: HiredText.body.copyWith(color: c.text),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: HiredText.body.copyWith(color: c.text3),
          prefixIcon: Icon(icon, color: c.text2),
          filled: true,
          fillColor: c.glassBottom,
          contentPadding: const EdgeInsets.symmetric(horizontal: HiredSpace.lg, vertical: 14),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(HiredRadii.button), borderSide: BorderSide(color: c.hair)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(HiredRadii.button), borderSide: BorderSide(color: c.hair)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(HiredRadii.button),
              borderSide: BorderSide(color: c.ember, width: 1.5)),
        ),
      );
}
