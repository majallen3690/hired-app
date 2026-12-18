import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/motion.dart';
import '../../../core/storage/app_dir.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/glass.dart';
import '../compare_flow.dart';
import '../domain/compare_models.dart';
import '../resume_flow.dart';

/// Paste up to three job descriptions and see which one the resume fits best.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key});

  @override
  ConsumerState<CompareScreen> createState() => _State();
}

class _State extends ConsumerState<CompareScreen> {
  final _fields = [TextEditingController(), TextEditingController()];

  @override
  void initState() {
    super.initState();
    // Start from a clean slate each visit so an old comparison never looks like the current one.
    Future.microtask(() => ref.read(compareProvider.notifier).reset());
  }

  @override
  void dispose() {
    for (final f in _fields) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _sample(String key) async {
    final text = (await rootBundle.loadString('assets/demo/jds/$key.txt')).trim();
    if (!mounted) return;
    final empty = _fields.indexWhere((f) => f.text.trim().isEmpty);
    setState(() => _fields[empty >= 0 ? empty : _fields.length - 1].text = text);
  }

  Widget _box(HiredPalette c, int i) => Padding(
        padding: const EdgeInsets.only(bottom: HiredSpace.md),
        child: TextField(
          controller: _fields[i],
          onChanged: (_) => setState(() {}),
          minLines: 4,
          maxLines: 7,
          style: HiredText.body.copyWith(color: c.text),
          decoration: InputDecoration(
            hintText: 'Paste job description ${i + 1}',
            hintStyle: HiredText.body.copyWith(color: c.text3),
            filled: true,
            fillColor: c.glassBottom,
            contentPadding: const EdgeInsets.all(HiredSpace.lg),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(HiredRadii.button), borderSide: BorderSide(color: c.hair)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(HiredRadii.button), borderSide: BorderSide(color: c.hair)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(HiredRadii.button), borderSide: BorderSide(color: c.ember, width: 1.5)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    final flow = ref.watch(resumeFlowProvider);
    final cmp = ref.watch(compareProvider);
    final ready = usableJds(_fields.map((f) => f.text)).length >= 2 && (flow.resume != null || flow.pdf != null);
    final ranked = rankedIndices(cmp.entries);

    return SafeArea(
      child: RevealListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(HiredSpace.screen, HiredSpace.md, HiredSpace.screen, 120),
        children: [
          Row(children: [
            IconButton(onPressed: () => context.pop(), tooltip: 'Back', icon: Icon(Icons.arrow_back_rounded, color: c.text)),
          ]),
          Text.rich(TextSpan(style: HiredText.h1.copyWith(color: c.text), children: [
            const TextSpan(text: 'Which job fits '),
            TextSpan(text: 'best', style: HiredText.h1Em),
            const TextSpan(text: '?'),
          ])),
          const SizedBox(height: HiredSpace.xs),
          Text('Paste two or three job descriptions. Your resume is matched to each and they are ranked.',
              style: HiredText.body.copyWith(color: c.text2)),
          const SizedBox(height: HiredSpace.xl),
          if (flow.resume == null && flow.pdf == null) ...[
            Glass(
              onTap: () => context.pop(),
              child: Row(children: [
                Icon(Icons.description_rounded, color: c.ember),
                const SizedBox(width: HiredSpace.md),
                Expanded(child: Text('Add your resume first, on the previous screen.', style: HiredText.body.copyWith(color: c.text))),
              ]),
            ),
            const SizedBox(height: HiredSpace.xl),
          ],
          if (AppDir.demo) ...[
            Wrap(spacing: HiredSpace.sm, runSpacing: HiredSpace.sm, children: [
              for (final (key, label) in const [('razorpay', 'Razorpay'), ('zoho', 'Zoho'), ('swiggy', 'Swiggy')])
                HiredChip(label: label, icon: Icons.work_outline_rounded, onTap: () => _sample(key)),
            ]),
            const SizedBox(height: HiredSpace.md),
          ],
          for (var i = 0; i < _fields.length; i++) _box(c, i),
          if (_fields.length < maxCompared)
            TextAction(
              label: 'Add a third job',
              onPressed: () => setState(() => _fields.add(TextEditingController())),
            ),
          const SizedBox(height: HiredSpace.lg),
          PrimaryButton(
            label: cmp.running ? 'Comparing…' : 'Compare jobs',
            icon: Icons.compare_arrows_rounded,
            onPressed: ready && !cmp.running ? () => ref.read(compareProvider.notifier).run(_fields.map((f) => f.text).toList()) : null,
          ),
          if (cmp.error != null) ...[
            const SizedBox(height: HiredSpace.md),
            Text(cmp.error!, style: HiredText.small.copyWith(color: c.bad)),
          ],
          if (cmp.entries.isNotEmpty) ...[
            const SizedBox(height: HiredSpace.xxl),
            const SectionLabel('Ranked by fit'),
            const SizedBox(height: HiredSpace.md),
            for (final i in ranked) _ResultCard(entries: cmp.entries, index: i, rank: ranked.indexOf(i) + 1),
            for (var i = 0; i < cmp.entries.length; i++)
              if (!ranked.contains(i)) _PendingCard(entry: cmp.entries[i], index: i),
          ],
        ],
      ),
    );
  }
}

class _ResultCard extends ConsumerWidget {
  const _ResultCard({required this.entries, required this.index, required this.rank});
  final List<CompareEntry> entries;
  final int index;
  final int rank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.hc;
    final e = entries[index];
    final r = e.result!;
    final missing = r.missingSkills.take(3).map((m) => m.skill).toList();
    final best = rank == 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: HiredSpace.md),
      child: Glass(
        onTap: () {
          ref.read(resumeFlowProvider.notifier).openResult(r, e.jd);
          context.go('/resume/result');
        },
        padding: const EdgeInsets.all(HiredSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(r.role, style: HiredText.body.copyWith(color: c.text, fontWeight: FontWeight.w600))),
            Tag(gapNote(entries, index), tone: best ? TagTone.ok : TagTone.warn),
          ]),
          const SizedBox(height: HiredSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${r.overall}', style: HiredText.num(44).copyWith(color: c.band(r.overall))),
            Text('%  match', style: HiredText.small.copyWith(color: c.text3)),
          ]),
          if (r.scoredBy != null)
            Text('Scored by the backup AI, not directly comparable', style: HiredText.small.copyWith(color: c.text3)),
          const SizedBox(height: HiredSpace.sm),
          _bar(c, 'Keywords', r.keywordScore),
          _bar(c, 'Meaning', r.semanticScore),
          _bar(c, 'Recruiter view', r.rubricScore),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: HiredSpace.sm),
            Text('Missing: ${missing.join(', ')}', style: HiredText.small.copyWith(color: c.text2)),
          ],
          const SizedBox(height: HiredSpace.sm),
          Text('Tap for the full breakdown', style: HiredText.tiny.copyWith(color: c.text3)),
        ]),
      ),
    );
  }

  Widget _bar(HiredPalette c, String label, int v) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          SizedBox(width: 104, child: Text(label, style: HiredText.tiny.copyWith(color: c.text3))),
          Expanded(child: AnimatedBar(value: v / 100, color: c.band(v), backgroundColor: c.track, minHeight: 5)),
          const SizedBox(width: HiredSpace.sm),
          SizedBox(width: 26, child: Text('$v', textAlign: TextAlign.right, style: HiredText.tiny.copyWith(color: c.text2))),
        ]),
      );
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.entry, required this.index});
  final CompareEntry entry;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    final failed = entry.status == CompareStatus.failed;
    return Padding(
      padding: const EdgeInsets.only(bottom: HiredSpace.md),
      child: Glass(
        padding: const EdgeInsets.all(HiredSpace.lg),
        child: Row(children: [
          if (failed)
            Icon(Icons.error_outline_rounded, color: c.bad)
          else
            SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.ember)),
          const SizedBox(width: HiredSpace.md),
          Expanded(
            child: Text(failed ? 'Job ${index + 1}: ${entry.error ?? 'could not be matched'}' : 'Matching job ${index + 1}…',
                style: HiredText.small.copyWith(color: failed ? c.bad : c.text2)),
          ),
        ]),
      ),
    );
  }
}
