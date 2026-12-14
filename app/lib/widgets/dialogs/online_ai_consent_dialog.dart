import 'package:flutter/material.dart';
import '../../services/privacy_consent_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// 🔐 OnlineAiConsentDialog: Explicit informed consent dialog required before
/// sending any reflection text to a cloud backend or third-party AI provider
/// (Apple Guidelines 5.1.1(i)/5.1.2(i) & Google Play User Data Policy).
class OnlineAiConsentDialog extends StatelessWidget {
  const OnlineAiConsentDialog({super.key});

  /// Shows the consent dialog and returns `true` if the user explicitly granted consent.
  static Future<bool> show(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => const OnlineAiConsentDialog(),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const ValueKey('online_ai_consent_dialog'),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: const [
          Icon(Icons.cloud_done_outlined, color: AppColors.primary),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Enable Online AI Mode?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'By default, Silver Lining runs 100% locally on your device so your reflections never leave your phone.',
              style: AppTypography.body.copyWith(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            _InfoBullet(
              title: 'Who receives your data:',
              body:
                  'Silver Lining AI Backend (api.silverlining.app) and Google Gemini AI (Google LLC).',
            ),
            const SizedBox(height: 8),
            _InfoBullet(
              title: 'What will be sent:',
              body:
                  'Only the thought text you submit for reframing and your selected language code (encrypted via TLS/HTTPS).',
            ),
            const SizedBox(height: 8),
            _InfoBullet(
              title: 'Why it is sent:',
              body:
                  'Solely to generate a positive perspective when the on-device AI model is not downloaded or active. Your inputs are never sold or used for advertising.',
            ),
            const SizedBox(height: 8),
            _InfoBullet(
              title: 'Your control:',
              body:
                  'You can disable Online AI and revoke consent anytime in Settings & Privacy.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('btn_decline_online_ai'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(
            'Keep Offline Only',
            style: TextStyle(color: Colors.white70),
          ),
        ),
        ElevatedButton(
          key: const ValueKey('btn_accept_online_ai'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () async {
            await PrivacyConsentService.instance.grantOnlineAiConsent();
            if (context.mounted) {
              Navigator.of(context).pop(true);
            }
          },
          child: const Text(
            'I Consent & Enable',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

class _InfoBullet extends StatelessWidget {
  final String title;
  final String body;

  const _InfoBullet({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
