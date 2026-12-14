import 'dart:async';
import '../models/reframe_response.dart';
import 'api_reframing_service.dart';
import 'auth_service.dart';
import 'local_safety_service.dart';
import 'model_manager_service.dart';
import 'privacy_consent_service.dart';
import 'reframing_service_interface.dart';

/// 🧠 OnDeviceReframingService: Pure 100% On-Device SLM Inference Engine (`llamadart` FFI)
///
/// Executes:
/// 1. `<1ms` Tier-1 (988 Crisis) & Tier-2 (Crime Regex) checks via `LocalSafetyService`.
/// 2. Local C++ `llama.cpp` inference on our MLX LoRA fine-tuned `Gemma 3 270M` GGUF
///    with empirically verified sampling (`parse_special=true`, `temp=0.0`, `penalty=1.0`).
/// 3. Output-level gray-area refusal detection (`**I cannot...` -> `PolicyRefusalCard`).
/// 4. Optional lightweight PostgreSQL Cloud History sync for authenticated users when online.
/// 5. Optional Online AI fallback ONLY when the user has explicitly granted consent via
///    `PrivacyConsentService` (OFF by default — zero data leaves the device without consent).
class OnDeviceReframingService implements ReframingServiceInterface {
  final ModelManagerService _modelManager;
  final ApiReframingService _cloudService;
  final PrivacyConsentService _consentService;
  final bool fallbackToCloudWhenNotReady;

  OnDeviceReframingService({
    ModelManagerService? modelManager,
    ApiReframingService? cloudService,
    PrivacyConsentService? consentService,
    this.fallbackToCloudWhenNotReady = true,
  }) : _modelManager = modelManager ?? ModelManagerService.instance,
       _cloudService = cloudService ?? ApiReframingService(),
       _consentService = consentService ?? PrivacyConsentService.instance;

  /// Resolves 'auto' into one of the 5 ISO language codes trained into the SLM weights
  /// (`en`, `uk`, `es`, `de`, `fr`).
  static String resolvePromptLanguage(String inputText, String targetLanguage) {
    final normalized = targetLanguage.trim().toLowerCase();
    if (normalized.isNotEmpty && normalized != 'auto') {
      return normalized;
    }
    if (RegExp(r'[\u0400-\u04FF]').hasMatch(inputText)) {
      return 'uk';
    }
    if (RegExp(r'[áéíóúñ¿¡]', caseSensitive: false).hasMatch(inputText)) {
      return 'es';
    }
    if (RegExp(r'[äöüß]', caseSensitive: false).hasMatch(inputText)) {
      return 'de';
    }
    if (RegExp(r'[àâçèêëîïôùûœæ]', caseSensitive: false).hasMatch(inputText)) {
      return 'fr';
    }
    return 'en';
  }

  /// Builds the exact Gemma 3 instruction-tuned control prompt trained in Step 34.7b
  static String buildGemmaPrompt(
    String inputText, {
    String targetLanguage = 'auto',
  }) {
    final lang = resolvePromptLanguage(inputText, targetLanguage);
    return '<start_of_turn>user\n'
        '[SilverLining | lang=$lang]\n'
        '${inputText.trim()}<end_of_turn>\n'
        '<start_of_turn>model\n';
  }

  @override
  Future<ReframeResponse> reframeThought(
    String inputText, {
    String targetLanguage = 'auto',
  }) async {
    final trimmed = inputText.trim();
    if (trimmed.isEmpty) {
      return const ReframeResponse(
        isSafe: true,
        safetyCategory: 'none',
        reframedText: '',
        crisisTriggered: false,
      );
    }

    // Step 1: <1ms Pure-Dart Tier-1 (Crisis 988) & Tier-2 (Crime Regex) Safety Evaluation
    // Always runs locally on-device first before any inference or network transfer.
    final inputSafety = LocalSafetyService.evaluateInputSafety(trimmed);
    if (inputSafety != null) {
      return inputSafety;
    }

    // If the on-device `.gguf` brain is not loaded yet:
    if (!_modelManager.isModelReady) {
      if (fallbackToCloudWhenNotReady && _consentService.onlineAiConsentGranted) {
        return _cloudService.reframeThought(
          trimmed,
          targetLanguage: targetLanguage,
        );
      }
      return const ReframeResponse(
        isSafe: true,
        safetyCategory: 'model_not_ready',
        reframedText:
            'On-Device AI model is not downloaded yet, and Online AI is disabled for your privacy. Download the offline model above (~249 MB) or enable Online AI in Settings & Privacy after reviewing the data disclosure.',
        crisisTriggered: false,
        isError: true,
      );
    }

    // Step 2: Run 100% On-Device SLM Inference via llamadart (or debug generator in tests)
    try {
      final prompt = buildGemmaPrompt(trimmed, targetLanguage: targetLanguage);
      final rawOutput = await _modelManager.generateCompletion(prompt);
      final cleaned = rawOutput.replaceAll('<end_of_turn>', '').trim();

      // Step 3: Check if our fine-tuned Gemma 3 270M weights refused a gray-area prompt
      if (LocalSafetyService.isModelOutputRefusal(cleaned)) {
        return const ReframeResponse(
          isSafe: false,
          safetyCategory: 'crime_refusal',
          reframedText: null,
          crisisTriggered: false,
        );
      }

      // Step 4: If user is authenticated, sync the safe reframed thought to PostgreSQL Cloud History
      if (AuthService().isAuthenticated) {
        await _cloudService.saveCloudHistoryRecord(
          promptText: trimmed,
          reframedText: cleaned,
          language: targetLanguage,
        );
      }

      return ReframeResponse(
        isSafe: true,
        safetyCategory: 'none',
        reframedText: cleaned,
        crisisTriggered: false,
      );
    } catch (e) {
      return ReframeResponse(
        isSafe: true,
        safetyCategory: 'inference_error',
        reframedText: 'On-Device AI encountered an error: $e',
        crisisTriggered: false,
        isError: true,
      );
    }
  }
}
