import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silver_lining_app/config/app_config.dart';
import 'package:silver_lining_app/models/reframe_response.dart';
import 'package:silver_lining_app/services/model_manager_service.dart';
import 'package:silver_lining_app/services/privacy_consent_service.dart';
import 'package:silver_lining_app/widgets/animations/typewriter_text.dart';
import 'package:silver_lining_app/widgets/cards/ai_model_status_card.dart';
import 'package:silver_lining_app/widgets/cards/error_feedback_card.dart';
import 'package:silver_lining_app/widgets/cards/reframed_perspective_card.dart';
import 'package:silver_lining_app/widgets/dialogs/legal_info_dialog.dart';
import 'package:silver_lining_app/widgets/dialogs/online_ai_consent_dialog.dart';
import 'package:silver_lining_app/widgets/dialogs/settings_privacy_sheet.dart';
import 'package:silver_lining_app/widgets/modals/report_content_modal.dart';

void main() {
  group('🏬 Store Compliance, AI Feedback & Privacy Controls Test Suite', () {
    setUp(() {
      PrivacyConsentService.instance.setConsentForTesting(false);
    });

    testWidgets(
      'ReframedPerspectiveCard shows AI-assisted label, transparency notice, and opens Report AI issue modal',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: ReframedPerspectiveCard(
                text: 'This is a positive AI reflection.',
                originalPrompt: 'I had a rough morning.',
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 2));

        expect(find.text('✨ AI-Assisted Perspective'), findsOneWidget);
        expect(find.byKey(const ValueKey('ai_transparency_notice')), findsOneWidget);
        expect(find.byType(TypewriterText), findsOneWidget);

        final reportBtn = find.byKey(const ValueKey('btn_report_ai_issue'));
        expect(reportBtn, findsOneWidget);

        await tester.tap(reportBtn);
        await tester.pumpAndSettle();

        expect(find.byType(ReportContentModal), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ReportContentModal),
            matching: find.text('Report AI issue'),
          ),
          findsOneWidget,
        );
        expect(find.text('No personal thought or AI output will be sent.'), findsOneWidget);
        expect(find.text('Send report'), findsOneWidget);
      },
    );

    testWidgets(
      'Incorrect-result report with all optional attachments OFF sends zero note/output content',
      (WidgetTester tester) async {
        AiIssueReportPayload? captured;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => ReportContentModal.show(
                    context,
                    contentSnippet: 'Sensitive AI output text',
                    originalPrompt: 'Sensitive personal thought',
                    affectedFeature: 'reframe_result',
                    onSubmitOverride: (payload) async {
                      captured = payload;
                      return true;
                    },
                  ),
                  child: const Text('Open Report'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Report'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('report_comment_field')),
          'Missed the main point',
        );
        await tester.pumpAndSettle();

        final sendBtn = find.byKey(const ValueKey('btn_send_report'));
        await tester.ensureVisible(sendBtn);
        await tester.tap(sendBtn);
        await tester.pumpAndSettle();

        expect(captured, isNotNull);
        expect(captured!.reason, equals('inaccurate'));
        expect(captured!.comment, equals('Missed the main point'));
        expect(captured!.affectedFeature, equals('reframe_result'));
        expect(captured!.appVersion, equals(AppConfig.appVersion));
        expect(captured!.aiOutputExcerpt, isNull);
        expect(captured!.originalPromptExcerpt, isNull);
      },
    );

    testWidgets(
      'Inappropriate-output report allows opting into editable AI excerpt and sends edited text',
      (WidgetTester tester) async {
        AiIssueReportPayload? captured;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => ReportContentModal.show(
                    context,
                    contentSnippet: 'Original AI output with private name',
                    originalPrompt: 'Original private thought',
                    affectedFeature: 'reframe_result',
                    onSubmitOverride: (payload) async {
                      captured = payload;
                      return true;
                    },
                  ),
                  child: const Text('Open Report'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Report'));
        await tester.pumpAndSettle();

        // Select "Offensive or inappropriate output"
        final offensiveOption = find.byKey(const ValueKey('report_reason_offensive'));
        await tester.ensureVisible(offensiveOption);
        await tester.tap(offensiveOption);
        await tester.pumpAndSettle();

        // Opt in to AI output excerpt and redact it
        final attachAiBox = find.byKey(const ValueKey('checkbox_attach_ai_output'));
        await tester.ensureVisible(attachAiBox);
        await tester.tap(attachAiBox);
        await tester.pumpAndSettle();

        final excerptField = find.byKey(const ValueKey('field_editable_ai_excerpt'));
        expect(excerptField, findsOneWidget);
        await tester.enterText(excerptField, 'Redacted AI output excerpt');
        await tester.pumpAndSettle();

        final sendBtn = find.byKey(const ValueKey('btn_send_report'));
        await tester.ensureVisible(sendBtn);
        await tester.tap(sendBtn);
        await tester.pumpAndSettle();

        expect(captured, isNotNull);
        expect(captured!.reason, equals('offensive'));
        expect(captured!.aiOutputExcerpt, equals('Redacted AI output excerpt'));
        expect(captured!.originalPromptExcerpt, isNull);
      },
    );

    testWidgets(
      'Cancelling report sends nothing; failed submission stays open and offers Retry',
      (WidgetTester tester) async {
        int submitAttempts = 0;
        bool shouldSucceed = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => ReportContentModal.show(
                    context,
                    affectedFeature: 'ai_error_state',
                    onSubmitOverride: (_) async {
                      submitAttempts++;
                      return shouldSucceed;
                    },
                  ),
                  child: const Text('Open Report'),
                ),
              ),
            ),
          ),
        );

        // 1. Cancel sends nothing
        await tester.tap(find.text('Open Report'));
        await tester.pumpAndSettle();
        final cancelBtn = find.byKey(const ValueKey('btn_cancel_report'));
        await tester.ensureVisible(cancelBtn);
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();
        expect(submitAttempts, equals(0));

        // 2. Offline / failed submission shows error banner and Retry button
        await tester.tap(find.text('Open Report'));
        await tester.pumpAndSettle();
        final sendBtn = find.byKey(const ValueKey('btn_send_report'));
        await tester.ensureVisible(sendBtn);
        await tester.tap(sendBtn);
        await tester.pumpAndSettle();

        expect(submitAttempts, equals(1));
        expect(find.byKey(const ValueKey('report_submit_error_banner')), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        // 3. Tapping Retry succeeds and closes modal
        shouldSucceed = true;
        await tester.ensureVisible(sendBtn);
        await tester.tap(sendBtn);
        await tester.pumpAndSettle();

        expect(submitAttempts, equals(2));
        expect(find.byType(ReportContentModal), findsNothing);
      },
    );

    testWidgets(
      'ErrorFeedbackCard allows reporting an AI issue even when there is no AI output',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: ErrorFeedbackCard(
                response: ReframeResponse(
                  isSafe: true,
                  safetyCategory: 'inference_error',
                  reframedText: 'On-Device AI encountered an error.',
                  crisisTriggered: false,
                  isError: true,
                ),
              ),
            ),
          ),
        );

        final reportErrorBtn = find.byKey(const ValueKey('btn_report_ai_error'));
        expect(reportErrorBtn, findsOneWidget);

        await tester.tap(reportErrorBtn);
        await tester.pumpAndSettle();

        expect(find.byType(ReportContentModal), findsOneWidget);
        expect(find.textContaining('ai_error_state_inference_error'), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsPrivacySheet exposes Privacy Policy and requires explicit consent for Online AI',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => SettingsPrivacySheet.show(context),
                  child: const Text('Open Settings'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Settings'));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('settings_privacy_sheet')), findsOneWidget);
        expect(find.byKey(const ValueKey('settings_privacy_policy_link')), findsOneWidget);
        expect(PrivacyConsentService.instance.onlineAiConsentGranted, isFalse);

        // Toggling Online AI ON opens explicit consent dialog identifying recipient
        await tester.tap(find.byKey(const ValueKey('switch_online_ai_consent')));
        await tester.pumpAndSettle();

        expect(find.byType(OnlineAiConsentDialog), findsOneWidget);
        expect(find.textContaining('Google Gemini AI (Google LLC)'), findsOneWidget);

        // Declining keeps Online AI OFF
        await tester.tap(find.byKey(const ValueKey('btn_decline_online_ai')));
        await tester.pumpAndSettle();
        expect(PrivacyConsentService.instance.onlineAiConsentGranted, isFalse);

        // Accepting enables Online AI
        await tester.tap(find.byKey(const ValueKey('switch_online_ai_consent')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('btn_accept_online_ai')));
        await tester.pumpAndSettle();
        expect(PrivacyConsentService.instance.onlineAiConsentGranted, isTrue);
      },
    );

    testWidgets(
      'AiModelStatusCard asks explicit size confirmation before downloading model (Apple 4.2.3(ii))',
      (WidgetTester tester) async {
        await ModelManagerService.instance.unloadAndDeleteCache();

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: AiModelStatusCard()),
          ),
        );

        await tester.tap(find.byKey(const ValueKey('download_offline_brain_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('confirm_model_download_dialog')), findsOneWidget);
        expect(find.textContaining('249.2 MB'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('btn_cancel_model_download_confirm')));
        await tester.pumpAndSettle();

        expect(ModelManagerService.instance.state, equals(OnDeviceModelState.notDownloaded));
      },
    );

    testWidgets('LegalInfoDialog renders medical disclaimer properly', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => LegalInfoDialog.showMedicalDisclaimer(context),
                child: const Text('Open Disclaimer'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Disclaimer'));
      await tester.pumpAndSettle();

      expect(find.text('🩺 Medical & Wellness Disclaimer'), findsOneWidget);
      expect(find.textContaining('Not Medical Care'), findsOneWidget);
      expect(find.text('Understood'), findsOneWidget);

      await tester.tap(find.text('Understood'));
      await tester.pumpAndSettle();

      expect(find.byType(LegalInfoDialog), findsNothing);
    });

    testWidgets('LegalInfoDialog renders updated Privacy Policy with external link', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => LegalInfoDialog.showPrivacyPolicy(context),
                child: const Text('Open Privacy'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Privacy'));
      await tester.pumpAndSettle();

      expect(find.text('🔒 Privacy Policy'), findsOneWidget);
      expect(find.textContaining('On-Device Local AI'), findsOneWidget);
      expect(find.textContaining('Account & Data Deletion'), findsOneWidget);
      expect(find.byKey(const ValueKey('btn_open_external_legal_url')), findsOneWidget);
      expect(find.text('Understood'), findsOneWidget);
    });
  });
}
