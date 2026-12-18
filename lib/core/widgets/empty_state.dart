import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'controls.dart';

/// A designed "nothing here yet": a quiet icon tile, one sentence on what will appear, and the single action that
/// fills it. Never a blank screen.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.hc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: HiredSpace.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: c.ember.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(HiredRadii.card),
                border: Border.all(color: c.ember.withValues(alpha: 0.28)),
              ),
              child: Icon(icon, color: c.ember, size: 28),
            ),
          ),
          const SizedBox(height: HiredSpace.lg),
          Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: HiredText.h2.copyWith(color: c.text))),
          const SizedBox(height: HiredSpace.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(message, textAlign: TextAlign.center, style: HiredText.body.copyWith(color: c.text2)),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: HiredSpace.xl),
            PrimaryButton(label: actionLabel!, onPressed: onAction, icon: Icons.arrow_forward_rounded),
          ],
        ],
      ),
    );
  }
}
