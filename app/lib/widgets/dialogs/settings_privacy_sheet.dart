import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../services/auth_service.dart';
import '../../services/model_manager_service.dart';
import '../../services/privacy_consent_service.dart';
import '../../theme/app_colors.dart';
import 'account_legal_dialog.dart';
import 'legal_info_dialog.dart';
import 'online_ai_consent_dialog.dart';

/// ⚙️ SettingsPrivacySheet: Accessible Settings & Privacy drawer for BOTH Guest and
/// Authenticated users — provides direct Privacy Policy links, Online AI explicit consent
/// toggle, On-Device AI model storage management, and Account/Data Deletion access.
class SettingsPrivacySheet extends StatelessWidget {
  const SettingsPrivacySheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const SettingsPrivacySheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        PrivacyConsentService.instance,
        ModelManagerService.instance,
        AuthService(),
      ]),
      builder: (context, _) {
        final consent = PrivacyConsentService.instance;
        final modelManager = ModelManagerService.instance;
        final isAuth = AuthService().isAuthenticated;

        return Material(
          key: const ValueKey('settings_privacy_sheet'),
          color: AppColors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: const [
                      Icon(Icons.privacy_tip_outlined, color: AppColors.primary),
                      SizedBox(width: 8),
                      Text(
                        'Settings & Privacy',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Control how Silver Lining processes your reflections and manage legal & privacy disclosures.',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  const SizedBox(height: 16),

                  // 1. Online AI Consent Control (OFF by default)
                  Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: Colors.white12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: SwitchListTile.adaptive(
                        key: const ValueKey('switch_online_ai_consent'),
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: const Text(
                          'Online AI Mode (Optional)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          consent.onlineAiConsentGranted
                              ? 'Enabled: sends prompts to Silver Lining Backend & Google Gemini AI when local model is inactive.'
                              : 'Disabled (Recommended): reflections stay 100% on your device.',
                          style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                        ),
                        value: consent.onlineAiConsentGranted,
                        onChanged: (nextValue) async {
                          if (nextValue) {
                            await OnlineAiConsentDialog.show(context);
                          } else {
                            await consent.revokeOnlineAiConsent();
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. On-Device AI Status & Storage
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.memory_rounded,
                          color: modelManager.isModelReady ? AppColors.success : Colors.white54,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'On-Device AI Model',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                modelManager.isModelReady
                                    ? 'Active offline (${modelManager.selectedTier.displayName})'
                                    : 'Not loaded (${modelManager.selectedTier.sizeMb.toStringAsFixed(1)} MB download)',
                                style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        if (modelManager.isModelReady)
                          TextButton(
                            onPressed: () => modelManager.unloadAndDeleteCache(deleteDiskFiles: true),
                            child: const Text(
                              'Remove',
                              style: TextStyle(color: AppColors.danger, fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3. Legal & Privacy Links
                  const Text(
                    'Privacy & Legal',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _SettingsTile(
                    tileKey: const ValueKey('settings_privacy_policy_link'),
                    icon: Icons.lock_outline,
                    title: 'Privacy Policy',
                    subtitle: 'View in-app summary or open public policy (${AppConfig.privacyPolicyUrl})',
                    onTap: () => LegalInfoDialog.showPrivacyPolicy(context),
                    trailing: IconButton(
                      key: const ValueKey('btn_launch_privacy_url'),
                      tooltip: 'Open Privacy Policy in Browser',
                      icon: const Icon(Icons.open_in_new, size: 18, color: AppColors.secondary),
                      onPressed: () => LegalInfoDialog.openExternalPolicyUrl(
                        AppConfig.privacyPolicyUrl,
                      ),
                    ),
                  ),
                  _SettingsTile(
                    tileKey: const ValueKey('settings_terms_link'),
                    icon: Icons.description_outlined,
                    title: 'Terms of Service & EULA',
                    subtitle: 'Safety rules, AI limitations & Apple Standard EULA',
                    onTap: () => LegalInfoDialog.showTermsOfService(context),
                  ),
                  _SettingsTile(
                    tileKey: const ValueKey('settings_medical_disclaimer_link'),
                    icon: Icons.health_and_safety_outlined,
                    title: 'Medical & Wellness Disclaimer',
                    subtitle: 'Self-reflection tool only — 988 crisis resources',
                    onTap: () => LegalInfoDialog.showMedicalDisclaimer(context),
                  ),
                  _SettingsTile(
                    tileKey: const ValueKey('settings_account_deletion_link'),
                    icon: Icons.delete_forever_outlined,
                    iconColor: AppColors.danger,
                    title: isAuth ? 'Account & Data Deletion' : 'Web Data Deletion Portal',
                    subtitle: isAuth
                        ? 'Delete your account and cloud history inside the app'
                        : 'Open public deletion request portal (${AppConfig.deleteAccountUrl})',
                    onTap: () {
                      if (isAuth) {
                        Navigator.of(context).pop();
                        AccountLegalDialog.show(context);
                      } else {
                        LegalInfoDialog.openExternalPolicyUrl(AppConfig.deleteAccountUrl);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text(
                      'Silver Lining AI • Version ${AppConfig.appVersion} • Text-Only (No Audio/Media Access)',
                      style: TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            ),
          ),
        );
      },
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final Key? tileKey;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  const _SettingsTile({
    this.tileKey,
    required this.icon,
    this.iconColor = Colors.white70,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Colors.white10),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: tileKey,
          dense: true,
          leading: Icon(icon, color: iconColor, size: 20),
          title: Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
          trailing: trailing ?? const Icon(Icons.chevron_right, color: Colors.white38, size: 18),
          onTap: onTap,
        ),
      ),
    );
  }
}
