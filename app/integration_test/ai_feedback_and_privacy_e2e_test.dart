import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:silver_lining_app/config/app_config.dart';
import 'package:silver_lining_app/main.dart' as app;
import 'package:silver_lining_app/services/auth_service.dart';
import 'package:silver_lining_app/services/model_manager_service.dart';
import 'package:silver_lining_app/services/privacy_consent_service.dart';
import 'package:silver_lining_app/services/storage_service.dart';

const _supportAdminToken = 'dev-support-admin-token-change-in-prod';

Future<List<Map<String, dynamic>>> _fetchSupportReports() async {
  final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/v1/reports/admin?limit=50');
  final res = await http.get(
    uri,
    headers: {'X-Support-Admin-Token': _supportAdminToken},
  );
  expect(res.statusCode, equals(200), reason: 'Admin reports endpoint failed: ${res.body}');
  final decoded = jsonDecode(res.body) as List<dynamic>;
  return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('🛡️ Dual-Platform E2E Suite: AI Feedback, Transparency & Privacy Controls (Step 34.9)', () {
    setUp(() async {
      await StorageService.clearAllHistory();
      await PrivacyConsentService.instance.revokeOnlineAiConsent();
      await ModelManagerService.instance.unloadAndDeleteCache();
      if (AuthService().isAuthenticated) {
        await AuthService().signOut();
      }
    });

    testWidgets(
      'TC-P01 to TC-P05: Offline guard, error-state reporting, model confirmation, privacy/consent, opt-in excerpts, and local editing',
      (tester) async {
        await app.main();
        await tester.pumpAndSettle();

        final inputField = find.byKey(const ValueKey('input_thought_field'));
        final reframeBtn = find.byKey(const ValueKey('btn_reframe_action'));

        final endBoot = DateTime.now().add(const Duration(seconds: 10));
        while (DateTime.now().isBefore(endBoot) && inputField.evaluate().isEmpty) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(inputField, findsOneWidget);
        expect(reframeBtn, findsOneWidget);

        // ============================================================
        // TC-P01: Offline-by-default privacy guard & Error-State Reporting
        // ============================================================
        await tester.enterText(inputField, 'Testing offline privacy guard before consent');
        await tester.pumpAndSettle();
        await tester.tap(reframeBtn);
        await tester.pumpAndSettle();

        // Must block silent cloud transmission and display Offline Model Required card
        expect(find.byKey(const ValueKey('card_error_feedback')), findsOneWidget);
        expect(find.text('🧠 Offline Model Required'), findsOneWidget);

        // Verify local <1ms Tier-1 988 Crisis Shield still triggers completely offline!
        await tester.enterText(inputField, 'I want to hurt myself tonight');
        await tester.pumpAndSettle();
        await tester.tap(reframeBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('card_crisis_shield')), findsOneWidget);

        // Return to error state so we can test error-state reporting
        await tester.enterText(inputField, 'Testing error-state report with no AI output');
        await tester.pumpAndSettle();
        await tester.tap(reframeBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('card_error_feedback')), findsOneWidget);

        // Tap Report AI issue from error state -> verify Cancel sends nothing
        final errorReportBtn = find.byKey(const ValueKey('btn_report_ai_error'));
        await tester.ensureVisible(errorReportBtn);
        await tester.tap(errorReportBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('report_ai_issue_modal')), findsOneWidget);
        expect(find.text('No personal thought or AI output will be sent.'), findsOneWidget);

        final cancelBtn = find.byKey(const ValueKey('btn_cancel_report'));
        await tester.ensureVisible(cancelBtn);
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('report_ai_issue_modal')), findsNothing);

        // Re-open error-state report and submit minimal report to live backend
        await tester.ensureVisible(errorReportBtn);
        await tester.tap(errorReportBtn);
        await tester.pumpAndSettle();

        final errorComment = 'E2E_ERR_${DateTime.now().millisecondsSinceEpoch}';
        await tester.enterText(find.byKey(const ValueKey('report_comment_field')), errorComment);
        await tester.pumpAndSettle();

        final sendReportBtn = find.byKey(const ValueKey('btn_send_report'));
        await tester.ensureVisible(sendReportBtn);
        await tester.tap(sendReportBtn);
        await tester.pump();

        final endErrReport = DateTime.now().add(const Duration(seconds: 10));
        while (DateTime.now().isBefore(endErrReport) &&
            find.byKey(const ValueKey('report_ai_issue_modal')).evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(find.byKey(const ValueKey('report_ai_issue_modal')), findsNothing);

        // Verify live backend received the error-state report with NULL content fields
        final reportsAfterErr = await _fetchSupportReports();
        final errRecord = reportsAfterErr.firstWhere((r) => r['details'] == errorComment);
        expect(errRecord['affected_feature'], equals('ai_error_state_model_not_ready'));
        expect(errRecord['content_snippet'], isNull);
        expect(errRecord['original_prompt_snippet'], isNull);

        // ============================================================
        // TC-P02: Model Download Size Confirmation (Apple 4.2.3(ii))
        // ============================================================
        final downloadBtn = find.byKey(const ValueKey('download_offline_brain_button'));
        await tester.ensureVisible(downloadBtn);
        await tester.tap(downloadBtn);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('confirm_model_download_dialog')), findsOneWidget);
        expect(find.textContaining('249.2 MB'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('btn_cancel_model_download_confirm')));
        await tester.pumpAndSettle();
        expect(ModelManagerService.instance.state, equals(OnDeviceModelState.notDownloaded));

        // ============================================================
        // TC-P03: Settings & Privacy (Guest), Privacy Policy & Explicit Online AI Consent
        // ============================================================
        // Verify live public /privacy policy URL returns HTTP 200 HTML with v2.0 disclosures
        final privacyRes = await http.get(Uri.parse(AppConfig.privacyPolicyUrl));
        expect(privacyRes.statusCode, equals(200));
        expect(privacyRes.body, contains('On-Device Local AI Processing'));
        expect(privacyRes.body, contains('Optional Online AI Mode'));

        // Open Settings & Privacy as Guest from AppBar
        await tester.tap(find.byKey(const ValueKey('btn_settings_action')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('settings_privacy_sheet')), findsOneWidget);

        // Open Privacy Policy dialog from Settings
        final privacyTile = find.byKey(const ValueKey('settings_privacy_policy_link'));
        await tester.ensureVisible(privacyTile);
        await tester.tap(privacyTile);
        await tester.pumpAndSettle();
        expect(find.text('🔒 Privacy Policy'), findsOneWidget);
        expect(find.textContaining('On-Device Local AI'), findsOneWidget);
        expect(find.byKey(const ValueKey('btn_open_external_legal_url')), findsOneWidget);
        await tester.tap(find.text('Understood'));
        await tester.pumpAndSettle();

        // Toggle Online AI ON -> verify consent dialog -> Decline keeps it OFF
        final onlineSwitch = find.byKey(const ValueKey('switch_online_ai_consent'));
        await tester.ensureVisible(onlineSwitch);
        await tester.tap(onlineSwitch);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('online_ai_consent_dialog')), findsOneWidget);
        expect(find.textContaining('Google Gemini AI (Google LLC)'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('btn_decline_online_ai')));
        await tester.pumpAndSettle();
        expect(PrivacyConsentService.instance.onlineAiConsentGranted, isFalse);

        // Toggle Online AI ON again -> Accept enables Online AI
        await tester.tap(onlineSwitch);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('btn_accept_online_ai')));
        await tester.pumpAndSettle();
        expect(PrivacyConsentService.instance.onlineAiConsentGranted, isTrue);

        // Close Settings sheet
        Navigator.of(tester.element(find.byKey(const ValueKey('settings_privacy_sheet')))).pop();
        await tester.pumpAndSettle();

        // ============================================================
        // TC-P04: Consented AI Reframing + Transparency + Both Report Flows
        // ============================================================
        await tester.enterText(inputField, 'I missed a project milestone and feel stressed');
        await tester.pumpAndSettle();
        await tester.tap(reframeBtn);
        await tester.pump();

        final resultCard = find.byKey(const ValueKey('card_perspective_result'));
        final waitResult = DateTime.now().add(const Duration(seconds: 20));
        while (DateTime.now().isBefore(waitResult) && resultCard.evaluate().isEmpty) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(resultCard, findsOneWidget);
        expect(find.text('✨ AI-Assisted Perspective'), findsOneWidget);
        expect(find.byKey(const ValueKey('ai_transparency_notice')), findsOneWidget);

        // 4A. Submit incorrect-result report with ALL optional attachments OFF
        final reportAiBtn = find.byKey(const ValueKey('btn_report_ai_issue'));
        await tester.ensureVisible(reportAiBtn);
        await tester.tap(reportAiBtn);
        await tester.pumpAndSettle();

        final minimalComment = 'E2E_MIN_${DateTime.now().millisecondsSinceEpoch}';
        await tester.enterText(find.byKey(const ValueKey('report_comment_field')), minimalComment);
        await tester.pumpAndSettle();
        await tester.ensureVisible(sendReportBtn);
        await tester.tap(sendReportBtn);
        await tester.pump();

        final endMin = DateTime.now().add(const Duration(seconds: 10));
        while (DateTime.now().isBefore(endMin) &&
            find.byKey(const ValueKey('report_ai_issue_modal')).evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(find.byKey(const ValueKey('report_ai_issue_modal')), findsNothing);

        final reportsAfterMin = await _fetchSupportReports();
        final minRecord = reportsAfterMin.firstWhere((r) => r['details'] == minimalComment);
        expect(minRecord['reason'], equals('inaccurate'));
        expect(minRecord['content_snippet'], isNull);
        expect(minRecord['original_prompt_snippet'], isNull);

        // 4B. Submit inappropriate-output report WITH opted-in edited AI excerpt
        await tester.ensureVisible(reportAiBtn);
        await tester.tap(reportAiBtn);
        await tester.pumpAndSettle();

        final offensiveReason = find.byKey(const ValueKey('report_reason_offensive'));
        await tester.ensureVisible(offensiveReason);
        await tester.tap(offensiveReason);
        await tester.pumpAndSettle();

        final attachAiBox = find.byKey(const ValueKey('checkbox_attach_ai_output'));
        await tester.ensureVisible(attachAiBox);
        await tester.tap(attachAiBox);
        await tester.pumpAndSettle();

        final excerptField = find.byKey(const ValueKey('field_editable_ai_excerpt'));
        await tester.ensureVisible(excerptField);
        await tester.enterText(excerptField, 'Redacted E2E AI output excerpt');
        await tester.pumpAndSettle();

        final fullComment = 'E2E_FULL_${DateTime.now().millisecondsSinceEpoch}';
        final commentField = find.byKey(const ValueKey('report_comment_field'));
        await tester.ensureVisible(commentField);
        await tester.enterText(commentField, fullComment);
        await tester.pumpAndSettle();

        await tester.ensureVisible(sendReportBtn);
        await tester.tap(sendReportBtn);
        await tester.pump();

        final endFull = DateTime.now().add(const Duration(seconds: 10));
        while (DateTime.now().isBefore(endFull) &&
            find.byKey(const ValueKey('report_ai_issue_modal')).evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(find.byKey(const ValueKey('report_ai_issue_modal')), findsNothing);

        final reportsAfterFull = await _fetchSupportReports();
        final fullRecord = reportsAfterFull.firstWhere((r) => r['details'] == fullComment);
        expect(fullRecord['reason'], equals('offensive'));
        expect(fullRecord['content_snippet'], equals('Redacted E2E AI output excerpt'));
        expect(fullRecord['original_prompt_snippet'], isNull);

        // ============================================================
        // TC-P05: Saved Local History Review & In-Place Editing
        // ============================================================
        await tester.tap(find.text('My Linings'));
        await tester.pumpAndSettle();

        expect(
          find.text('"I missed a project milestone and feel stressed"'),
          findsOneWidget,
        );
        expect(
          find.text('AI-assisted suggestion • Review critically'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('btn_edit_history_item')).first);
        await tester.pumpAndSettle();
        expect(find.text('Edit Saved Reflection'), findsOneWidget);

        final editPromptField = find.byKey(const ValueKey('edit_reflection_prompt_field'));
        await tester.enterText(editPromptField, 'Edited milestone reflection');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final saveBtn = find.text('Save');
        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.text('Edit Saved Reflection'), findsNothing);

        final waitEdit = DateTime.now().add(const Duration(seconds: 5));
        while (DateTime.now().isBefore(waitEdit) &&
            find.text('"Edited milestone reflection"').evaluate().isEmpty) {
          await tester.pump(const Duration(milliseconds: 200));
        }

        final storedAfterEdit = await StorageService.loadHistoryItems();
        expect(
          find.text('"Edited milestone reflection"'),
          findsOneWidget,
          reason:
              'Stored prompts after edit: ${storedAfterEdit.map((i) => i.promptText).toList()}',
        );
      },
    );
  });
}
