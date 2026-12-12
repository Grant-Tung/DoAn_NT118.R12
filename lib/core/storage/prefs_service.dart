import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrefsService {
  PrefsService(this._prefs);

  final SharedPreferences _prefs;

  static const _onboardingDoneKey = 'onboarding_done';
  static const _legalAcceptedKey = 'legal_accepted';
  static const _analyticsOptInKey = 'analytics_opt_in';
  static const _skippedLoginKey = 'skipped_login';
  static const _themeModeKey = 'theme_mode';
  static const _localeCodeKey = 'locale_code';
  // Phiên đăng nhập bền: JSON của User đã đăng nhập. Cố ý KHÔNG dùng
  // tiền tố tp_v1_ để "Đặt lại dữ liệu demo" không đăng xuất người dùng.
  static const _sessionUserKey = 'session_user_json';

  /// JSON người dùng của phiên đăng nhập gần nhất, null nếu chưa đăng
  /// nhập hoặc đã đăng xuất. AuthNotifier tự encode/decode với User.
  String? get sessionUserJson => _prefs.getString(_sessionUserKey);

  Future<void> setSessionUserJson(String? json) async {
    if (json == null) {
      await _prefs.remove(_sessionUserKey);
    } else {
      await _prefs.setString(_sessionUserKey, json);
    }
  }

  /// Mã ngôn ngữ giao diện đã chọn (vi/en/zh/...) hoặc null = theo hệ thống.
  String? get localeCode => _prefs.getString(_localeCodeKey);

  Future<void> setLocaleCode(String? code) async {
    if (code == null) {
      await _prefs.remove(_localeCodeKey);
    } else {
      await _prefs.setString(_localeCodeKey, code);
    }
  }

  bool get onboardingDone => _prefs.getBool(_onboardingDoneKey) ?? false;
  Future<void> setOnboardingDone(bool value) =>
      _prefs.setBool(_onboardingDoneKey, value);

  bool get legalAccepted => _prefs.getBool(_legalAcceptedKey) ?? false;
  Future<void> setLegalAccepted(bool value) =>
      _prefs.setBool(_legalAcceptedKey, value);

  bool get analyticsOptIn => _prefs.getBool(_analyticsOptInKey) ?? false;
  Future<void> setAnalyticsOptIn(bool value) =>
      _prefs.setBool(_analyticsOptInKey, value);

  bool get skippedLogin => _prefs.getBool(_skippedLoginKey) ?? false;
  Future<void> setSkippedLogin(bool value) =>
      _prefs.setBool(_skippedLoginKey, value);

  ThemeMode get themeMode {
    final raw = _prefs.getString(_themeModeKey);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(_themeModeKey, mode.name);
}

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override in main.dart'),
);

final prefsServiceProvider = Provider<PrefsService>(
  (ref) => PrefsService(ref.watch(sharedPreferencesProvider)),
);
