import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/deeplink/deep_link_service.dart';
import 'core/localization/app_strings.dart';
import 'core/localization/locale_provider.dart';
import 'core/router/app_router.dart';
import 'core/storage/local_demo_store.dart';
import 'core/storage/prefs_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // rà soát khởi động: đây là việc duy nhất chạy đồng bộ trước
  // frame đầu, và nó chỉ là đọc SharedPreferences trên đĩa cục bộ
  // (không mạng, không decode ảnh/font, không khởi tạo repository).
  // Mọi thứ nặng khác đều lazy sau frame đầu: khôi phục phiên auth chạy
  // trong SplashScreen.initState (có timeout 6s), feed/explore/trip
  // tải bằng Future.microtask trong provider build, deep link gắn sau
  // frame đầu (xem _TravelPlannerAppState). Vì vậy KHÔNG dời việc đọc
  // prefs này đi — nó là dữ liệu PrefsService cần ngay để quyết định
  // route khởi động (onboarding/legal/auth/home).
  final prefs = await SharedPreferences.getInstance();
  // Dùng chung instance này cho mọi LocalDemoStore trong app: dữ liệu
  // local (chuyến/bài/tin nhắn) đọc/ghi ngay từ frame đầu, không chờ
  // gọi lại plugin lúc khởi động lạnh.
  LocalDemoStore.sharedInstance = prefs;

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const TravelPlannerApp(),
    ),
  );
}

class TravelPlannerApp extends ConsumerStatefulWidget {
  const TravelPlannerApp({super.key});

  @override
  ConsumerState<TravelPlannerApp> createState() => _TravelPlannerAppState();
}

class _TravelPlannerAppState extends ConsumerState<TravelPlannerApp> {
  @override
  void initState() {
    super.initState();
    // gắn lắng nghe deep link / share intent 1 lần SAU frame đầu
    // (post-frame callback), không làm trong build nữa. Trước đây
    // `build()` gọi `ref.read(deepLinkServiceProvider).attach(...)` mỗi
    // lần build lại (dù service đã tự guard `_attached`, việc đọc
    // provider + tạo AppLinks vẫn chạy trong đường vẽ frame đầu).
    // Hành vi không đổi: attach vẫn chỉ chạy 1 lần, splash vẫn hiện
    // Grunt + timeout 6s như cũ.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(deepLinkServiceProvider).attach(ref.read(appRouterProvider));
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeProvider);
    // ngôn ngữ do người dùng chọn (null = theo hệ thống).
    final locale = ref.watch(localeProvider);

    return MaterialApp.router(
      title: 'TravelPlanner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      // Mặc định toàn app cho icon status bar theo độ sáng theme:
      // nền sáng -> icon tối, nền tối -> icon sáng. Phủ cả các màn
      // không có AppBar (Đăng nhập, Bảng tin, Thông báo...). Màn có
      // nền đặc biệt tự ghi đè bằng AnnotatedRegion riêng (Bản đồ
      // luôn icon tối vì tile sáng, onboarding/splash icon sáng).
      builder: (context, child) {
        final brightness = switch (themeMode) {
          ThemeMode.light => Brightness.light,
          ThemeMode.dark => Brightness.dark,
          ThemeMode.system => MediaQuery.platformBrightnessOf(context),
        };
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
          child: child ?? const SizedBox.shrink(),
        );
      },
      locale: locale,
      // Để date picker, dialog hệ thống... hiển thị tiếng Việt.
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppStrings.supportedLocales,
    );
  }
}
