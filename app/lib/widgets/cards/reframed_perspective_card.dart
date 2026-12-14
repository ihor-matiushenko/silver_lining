import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../animations/typewriter_text.dart';
import '../glass_card.dart';
import '../modals/report_content_modal.dart';
import '../status_badge.dart';

/// ✨ Standalone Card Component for Safe Positive AI Perspective Output
/// Includes explicit AI-assisted transparency notice & privacy-first "Report AI issue" action.
class ReframedPerspectiveCard extends StatelessWidget {
  final String text;
  final String? originalPrompt;

  const ReframedPerspectiveCard({
    super.key,
    required this.text,
    this.originalPrompt,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: AppColors.success,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: StatusBadge(
                  label: '✨ AI-Assisted Perspective',
                  color: AppColors.success,
                ),
              ),
              TextButton.icon(
                key: const ValueKey('btn_report_ai_issue'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white60,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.flag_outlined, size: 16),
                label: const Text('Report AI issue', style: TextStyle(fontSize: 11.5)),
                onPressed: () => ReportContentModal.show(
                  context,
                  contentSnippet: text,
                  originalPrompt: originalPrompt,
                  affectedFeature: 'reframe_result',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TypewriterText(
            text: text,
            style: AppTypography.body,
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 8),
          Row(
            children: const [
              Icon(Icons.info_outline, size: 13, color: Colors.white38),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'AI-assisted suggestions can be inaccurate or unhelpful. Review critically.',
                  key: ValueKey('ai_transparency_notice'),
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
