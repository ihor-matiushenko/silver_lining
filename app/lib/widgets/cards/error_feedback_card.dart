import 'package:flutter/material.dart';
import '../../models/reframe_response.dart';
import '../../screens/auth_screen.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../dialogs/online_ai_consent_dialog.dart';
import '../glass_card.dart';
import '../modals/report_content_modal.dart';
import '../status_badge.dart';

/// ⚠️ Standalone Card Component for Rate Limiting, Offline Model & AI Error Feedback.
/// Includes "Report AI issue" so users can report failures even when there is no AI output.
class ErrorFeedbackCard extends StatelessWidget {
  final ReframeResponse response;
  final String? originalPrompt;

  const ErrorFeedbackCard({
    super.key,
    required this.response,
    this.originalPrompt,
  });

  @override
  Widget build(BuildContext context) {
    final isRateLimit = response.safetyCategory == 'rate_limited';
    final isModelNotReady = response.safetyCategory == 'model_not_ready';
    final borderColor = isRateLimit ? AppColors.secondary : AppColors.warning;
    final badgeLabel = isRateLimit
        ? '⏳ Daily Limit Reached'
        : (isModelNotReady ? '🧠 Offline Model Required' : '⚠️ AI Error Notice');

    return GlassCard(
      borderColor: borderColor,
      backgroundColor: borderColor.withValues(alpha: 0.1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: StatusBadge(label: badgeLabel, color: borderColor)),
              TextButton.icon(
                key: const ValueKey('btn_report_ai_error'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white70,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.flag_outlined, size: 15),
                label: const Text('Report AI issue', style: TextStyle(fontSize: 11.5)),
                onPressed: () => ReportContentModal.show(
                  context,
                  originalPrompt: originalPrompt,
                  affectedFeature: 'ai_error_state_${response.safetyCategory}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            response.reframedText ?? 'Unable to process your thought right now.',
            style: AppTypography.body,
          ),
          if (isModelNotReady) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              key: const ValueKey('btn_enable_online_ai_from_notice'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
                minimumSize: const Size(double.infinity, 42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.cloud_done_outlined, size: 17),
              label: const Text(
                'Review & Enable Online AI Mode',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              onPressed: () => OnlineAiConsentDialog.show(context),
            ),
          ],
          if (isRateLimit) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.lock_open, color: Colors.white, size: 18),
              label: const Text(
                'Sign In / Register for Unlimited Reframings',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AuthScreen(
                      onAuthSuccess: () => Navigator.of(context).pop(),
                      onContinueAsGuest: () => Navigator.of(context).pop(),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
