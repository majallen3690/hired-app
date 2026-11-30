import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/skeleton.dart';
import '../resume_flow.dart';

void showLinkedInSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    sheetAnimationStyle: hiredSheetMotion,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: context.hc.ink2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(HiredRadii.card))),
    builder: (_) => const _LinkedInSheet(),
  );
}

class _LinkedInSheet extends ConsumerStatefulWidget {
  const _LinkedInSheet();

  @override
  ConsumerState<_LinkedInSheet> createState() => _LinkedInSheetState();
}

class _LinkedInSheetState extends ConsumerState<_LinkedInSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _done(Future<bool?> work) async {
    final ok = await work;
    if (ok == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    final flow = ref.watch(resumeFlowProvider);
    final notifier = ref.read(resumeFlowProvider.notifier);
    final busy = flow.linkedinBusy;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(HiredSpace.screen, HiredSpace.xl, HiredSpace.screen, HiredSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add your LinkedIn profile', style: HiredText.h2.copyWith(color: c.text)),
            const SizedBox(height: HiredSpace.xs),
            Text(
              'The interviewer and the match will use anything here that your resume leaves out. '
              'Your resume stays the main source and is never rewritten.',
              style: HiredText.small.copyWith(color: c.text2),
            ),
            const SizedBox(height: HiredSpace.lg),
            if (busy) ...[
              const SkeletonCards(count: 2),
              const SizedBox(height: HiredSpace.md),
              Text('Reading your profile…', style: HiredText.small.copyWith(color: c.text3)),
            ] else ...[
              Glass(
                padding: const EdgeInsets.all(HiredSpace.lg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Option 1: the PDF from LinkedIn', style: HiredText.body.copyWith(color: c.text, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('On LinkedIn open your profile, tap More (or Resources), then Save to PDF.',
                      style: HiredText.small.copyWith(color: c.text2)),
                  const SizedBox(height: HiredSpace.md),
                  OutlineAction(
                    label: 'Choose LinkedIn PDF',
                    icon: Icons.upload_file_rounded,
                    onPressed: () => _done(notifier.pickLinkedInPdf()),
                  ),
                ]),
              ),
              const SizedBox(height: HiredSpace.md),
              Glass(
                padding: const EdgeInsets.all(HiredSpace.lg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Option 2: paste the text', style: HiredText.body.copyWith(color: c.text, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('Copy your About, Experience, Projects and Skills sections.',
                      style: HiredText.small.copyWith(color: c.text2)),
                  const SizedBox(height: HiredSpace.md),
                  TextField(
                    controller: _text,
                    minLines: 4,
                    maxLines: 8,
                    onChanged: (_) => setState(() {}),
                    style: HiredText.body.copyWith(color: c.text),
                    decoration: InputDecoration(
                      hintText: 'Paste your profile text',
                      hintStyle: HiredText.body.copyWith(color: c.text3),
                      filled: true,
                      fillColor: c.glassBottom,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(HiredRadii.button),
                        borderSide: BorderSide(color: c.hair),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(HiredRadii.button),
                        borderSide: BorderSide(color: c.hair),
                      ),
                    ),
                  ),
                  const SizedBox(height: HiredSpace.md),
                  PrimaryButton(
                    label: 'Add pasted text',
                    icon: Icons.add_rounded,
                    onPressed: _text.text.trim().length < 80 ? null : () => _done(notifier.importLinkedIn(text: _text.text)),
                  ),
                ]),
              ),
            ],
            if (flow.linkedinError != null) ...[
              const SizedBox(height: HiredSpace.md),
              Text(flow.linkedinError!, style: HiredText.small.copyWith(color: c.bad)),
            ],
          ],
        ),
      ),
    );
  }
}
