import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/history_item.dart';

/// 💾 StorageService: Manages local offline device persistence for reframed history & favorites.
class StorageService {
  static const String _storageKey = 'silver_lining_history_v1';

  /// 🔔 Reactive notifier signaling changes to local device storage (saves, deletions, clears)
  static final ValueNotifier<int> historyRevision = ValueNotifier<int>(0);

  /// Loads all history items saved on the device.
  static Future<List<HistoryItem>> loadHistoryItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonString = prefs.getString(_storageKey);
      if (jsonString == null || jsonString.isEmpty) return [];

      final List<dynamic> jsonList = jsonDecode(jsonString);
      return jsonList
          .map((item) => HistoryItem.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Saves a new history item to the top of the local storage list.
  static Future<bool> saveHistoryItem(HistoryItem newItem) async {
    try {
      final items = await loadHistoryItems();
      items.insert(0, newItem); // Add to top of history list

      final prefs = await SharedPreferences.getInstance();
      final String jsonString = jsonEncode(items.map((i) => i.toJson()).toList());
      final success = await prefs.setString(_storageKey, jsonString);
      if (success) {
        historyRevision.value++;
      }
      return success;
    } catch (e) {
      return false;
    }
  }

  /// Toggles favorite status of an item by ID.
  static Future<bool> toggleFavorite(String id) async {
    try {
      final items = await loadHistoryItems();
      for (final item in items) {
        if (item.id == id) {
          item.isFavorite = !item.isFavorite;
          break;
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final String jsonString = jsonEncode(items.map((i) => i.toJson()).toList());
      return await prefs.setString(_storageKey, jsonString);
    } catch (e) {
      return false;
    }
  }

  /// Updates an existing history item in place by ID (supports user edits).
  static Future<bool> updateHistoryItem(HistoryItem updatedItem) async {
    try {
      final items = await loadHistoryItems();
      final idx = items.indexWhere((i) => i.id == updatedItem.id);
      if (idx == -1) return false;
      items[idx] = updatedItem;

      final prefs = await SharedPreferences.getInstance();
      final String jsonString = jsonEncode(items.map((i) => i.toJson()).toList());
      final success = await prefs.setString(_storageKey, jsonString);
      if (success) {
        historyRevision.value++;
      }
      return success;
    } catch (e) {
      return false;
    }
  }

  /// Deletes a history item by ID.
  static Future<bool> deleteHistoryItem(String id) async {
    try {
      final items = await loadHistoryItems();
      items.removeWhere((item) => item.id == id);

      final prefs = await SharedPreferences.getInstance();
      final String jsonString = jsonEncode(items.map((i) => i.toJson()).toList());
      final success = await prefs.setString(_storageKey, jsonString);
      if (success) {
        historyRevision.value++;
      }
      return success;
    } catch (e) {
      return false;
    }
  }

  /// Clears all local history data.
  static Future<bool> clearAllHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final success = await prefs.remove(_storageKey);
      historyRevision.value++;
      return success;
    } catch (e) {
      return false;
    }
  }

  static const String _languageKey = 'silver_lining_user_language_pref';

  /// Retrieves user-selected language preference ('system' or ISO code like 'uk', 'en', etc.).
  static Future<String?> getSavedLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_languageKey);
    } catch (e) {
      return null;
    }
  }

  /// Persists user-selected language preference.
  static Future<bool> saveLanguage(String langCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(_languageKey, langCode);
    } catch (e) {
      return false;
    }
  }

  static const String _onlineAiConsentKey = 'silver_lining_online_ai_consent_v1';

  /// Returns true ONLY if the user has explicitly consented to Online/Cloud AI processing.
  static Future<bool> getOnlineAiConsent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_onlineAiConsentKey) ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Persists explicit Online/Cloud AI consent choice.
  static Future<bool> saveOnlineAiConsent(bool granted) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setBool(_onlineAiConsentKey, granted);
    } catch (e) {
      return false;
    }
  }
}
