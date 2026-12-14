import 'package:flutter/foundation.dart';
import 'storage_service.dart';

/// 🔐 PrivacyConsentService: Manages explicit user consent for optional Online/Cloud AI.
///
/// Online AI mode is strictly OFF by default (`onlineAiConsentGranted == false`) so no
/// user reflection text ever leaves the device without an explicit, informed opt-in
/// identifying the recipient (Silver Lining backend & Google Gemini AI).
class PrivacyConsentService extends ChangeNotifier {
  PrivacyConsentService._internal();
  static final PrivacyConsentService instance = PrivacyConsentService._internal();

  bool _onlineAiConsentGranted = false;
  bool _loaded = false;

  bool get onlineAiConsentGranted => _onlineAiConsentGranted;
  bool get isLoaded => _loaded;

  /// Loads persisted consent flag from local device storage.
  Future<void> load() async {
    _onlineAiConsentGranted = await StorageService.getOnlineAiConsent();
    _loaded = true;
    notifyListeners();
  }

  /// Records affirmative consent to use Online/Cloud AI processing.
  Future<void> grantOnlineAiConsent() async {
    _onlineAiConsentGranted = true;
    _loaded = true;
    await StorageService.saveOnlineAiConsent(true);
    notifyListeners();
  }

  /// Revokes Online/Cloud AI consent, returning immediately to offline-only mode.
  Future<void> revokeOnlineAiConsent() async {
    _onlineAiConsentGranted = false;
    _loaded = true;
    await StorageService.saveOnlineAiConsent(false);
    notifyListeners();
  }

  @visibleForTesting
  void setConsentForTesting(bool granted) {
    _onlineAiConsentGranted = granted;
    _loaded = true;
    notifyListeners();
  }
}
