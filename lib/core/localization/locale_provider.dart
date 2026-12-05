import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/prefs_service.dart';
import 'app_strings.dart';

/// Ngôn ngữ giao diện do người dùng chọn (P2-12).
///
/// `null` = theo ngôn ngữ hệ thống (mặc định). Lựa chọn được lưu vào
/// SharedPreferences qua `PrefsService.localeCode` và áp dụng lại khi
/// mở app. Chỉ nhận 12 mã trong `AppStrings.supportedLocales`; mã lạ
/// (vd. dữ liệu cũ hỏng) thì coi như theo hệ thống.
class LocaleNotifier extends Notifier<Locale?> {
  @override
  Locale? build() {
    final code = ref.read(prefsServiceProvider).localeCode;
    if (code == null || code.isEmpty) return null;
    if (!AppStrings.supportedLocales.any((l) => l.languageCode == code)) {
      return null;
    }
    return Locale(code);
  }

  Future<void> setLocale(Locale? locale) async {
    state = locale;
    await ref
        .read(prefsServiceProvider)
        .setLocaleCode(locale?.languageCode);
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale?>(
  LocaleNotifier.new,
);
