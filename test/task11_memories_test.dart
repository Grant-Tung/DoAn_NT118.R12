import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/memories/application/memories_provider.dart';
import 'package:travelplanner/features/memories/data/memories_repository.dart';
import 'package:travelplanner/features/memories/presentation/memories_screen.dart';

/// Task 11 (hạng mục 3) — Kỷ niệm chuyến đi:
/// - Lưới ảnh mẫu sẵn + thêm ảnh mẫu trong app (lưu `tp_v1_memories`,
///   hiện badge "Của tôi"), xóa được ảnh của mình.
/// - Ghi chú checklist: thêm + tick + xóa, lưu local.
/// - Mở lại app (container mới đọc SharedPreferences) còn nguyên cả ảnh
///   lẫn checklist đã tick.
/// - Ảnh thư viện copy vào `user_media/`, JSON chỉ giữ path tương đối.
/// - Không tràn ở 320×700 / 360×800, Light & Dark.

const _tripId = 'trip_memories_test';

Widget _app(ProviderContainer container, {bool dark = false}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const MemoriesScreen(
        tripId: _tripId,
        tripTitle: 'Hà Nội 3 ngày 2 đêm',
      ),
    ),
  );
}

Future<void> _pumpSteps(WidgetTester tester, [int steps = 6]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

Future<void> _loadAppFonts() async {
  final loader = FontLoader('BeVietnamPro')
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
  await loader.load();
}

List<Map<String, dynamic>> _storedItems(SharedPreferences prefs) {
  final raw = prefs.getString(LocalDemoStore.memoriesKey);
  if (raw == null) return [];
  return [
    for (final item in jsonDecode(raw) as List)
      Map<String, dynamic>.from(item as Map),
  ];
}

void main() {
  setUpAll(_loadAppFonts);

  testWidgets(
    'thêm ghi chú + tick + thêm ảnh mẫu -> lưu tp_v1_memories, mở lại '
    'còn nguyên, xóa được ảnh/ghi chú của mình',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(_app(container));
      await _pumpSteps(tester);

      // Ảnh + ghi chú mẫu hiện sẵn.
      expect(find.text('Kỷ niệm chuyến đi'), findsOneWidget);
      expect(find.text('Bình minh Hồ Gươm'), findsOneWidget);
      var state = container.read(memoriesProvider(_tripId));
      expect(state.photos.length, 6);
      expect(state.notes.length, 3);

      // Thêm ghi chú checklist.
      final noteInput = find.byKey(const ValueKey('memories_note_input'));
      await tester.ensureVisible(noteInput);
      await _pumpSteps(tester, 2);
      await tester.enterText(noteInput, 'Mua quà cho mẹ');
      await tester.tap(find.byKey(const ValueKey('memories_add_note')));
      await _pumpSteps(tester);
      expect(find.text('Mua quà cho mẹ'), findsOneWidget);

      state = container.read(memoriesProvider(_tripId));
      final myNote = state.notes.singleWhere((n) => n.text == 'Mua quà cho mẹ');
      expect(myNote.done, isFalse);
      expect(myNote.tripId, _tripId);

      // Tick ghi chú vừa thêm.
      final check = find.byKey(ValueKey('memory_note_check_${myNote.id}'));
      await tester.ensureVisible(check);
      await _pumpSteps(tester, 2);
      await tester.tap(check);
      await _pumpSteps(tester);
      state = container.read(memoriesProvider(_tripId));
      expect(state.notes.singleWhere((n) => n.id == myNote.id).done, isTrue);

      // JSON đã lưu trong prefs: ghi chú của mình, đã tick.
      var stored = _storedItems(prefs);
      final storedNote = stored.singleWhere((e) => e['id'] == myNote.id);
      expect(storedNote['kind'], 'note');
      expect(storedNote['done'], isTrue);

      // Thêm ảnh mẫu trong app qua sheet chọn ảnh.
      final addPhoto = find.byKey(const ValueKey('memories_add_photo'));
      await tester.ensureVisible(addPhoto);
      await _pumpSteps(tester, 2);
      await tester.tap(addPhoto);
      await _pumpSteps(tester, 3);
      await tester.tap(find.byKey(const ValueKey('memories_pick_sample')));
      await _pumpSteps(tester, 3);
      await tester.tap(find.byKey(const ValueKey('memories_sample_photo_1')));
      await _pumpSteps(tester, 2);
      await tester.tap(find.byKey(const ValueKey('memories_sample_confirm')));
      await _pumpSteps(tester, 10); // chờ toast tự tắt

      // Ảnh mới hiện trong lưới với badge "Của tôi", lưu path asset.
      expect(find.text('Của tôi'), findsOneWidget);
      state = container.read(memoriesProvider(_tripId));
      expect(state.photos.length, 7);
      final myPhoto = state.photos.singleWhere((p) => p.isMine);
      expect(myPhoto.imagePath, startsWith('assets/'));
      stored = _storedItems(prefs);
      final storedPhoto = stored.singleWhere((e) => e['id'] == myPhoto.id);
      expect(storedPhoto['kind'], 'photo');
      expect(storedPhoto['tripId'], _tripId);

      // Mở lại app: container mới, đọc lại SharedPreferences.
      container.dispose();
      container = ProviderContainer();
      await tester.pumpWidget(_app(container));
      await _pumpSteps(tester);
      state = container.read(memoriesProvider(_tripId));
      expect(state.photos.length, 7, reason: 'ảnh phải còn sau khi mở lại');
      expect(find.text('Của tôi'), findsOneWidget);
      final reopenedNote = state.notes.singleWhere((n) => n.id == myNote.id);
      expect(reopenedNote.done, isTrue, reason: 'tick phải còn sau mở lại');
      final reopenedCheck = find.byKey(
        ValueKey('memory_note_check_${myNote.id}'),
      );
      await tester.ensureVisible(reopenedCheck);
      await _pumpSteps(tester, 2);
      expect(tester.widget<Checkbox>(reopenedCheck).value, isTrue);

      // Xóa ảnh của mình (có hộp xác nhận).
      final deletePhoto = find.byKey(
        ValueKey('memory_delete_photo_${myPhoto.id}'),
      );
      await tester.ensureVisible(deletePhoto);
      await _pumpSteps(tester, 2);
      await tester.tap(deletePhoto);
      await _pumpSteps(tester, 3);
      await tester.tap(
        find.byKey(const ValueKey('memories_delete_photo_confirm')),
      );
      await _pumpSteps(tester, 10);
      expect(find.text('Của tôi'), findsNothing);
      state = container.read(memoriesProvider(_tripId));
      expect(state.photos.length, 6);
      expect(_storedItems(prefs).any((e) => e['id'] == myPhoto.id), isFalse);

      // Xóa ghi chú của mình.
      final deleteNote = find.byKey(
        ValueKey('memory_note_delete_${myNote.id}'),
      );
      await tester.ensureVisible(deleteNote);
      await _pumpSteps(tester, 2);
      await tester.tap(deleteNote);
      await _pumpSteps(tester);
      expect(find.text('Mua quà cho mẹ'), findsNothing);
      expect(_storedItems(prefs).any((e) => e['id'] == myNote.id), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  test('ảnh thư viện copy vào user_media/, JSON chỉ lưu path tương đối, '
      'đọc lại còn', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final docsDir = await Directory.systemTemp.createTemp('memories_test_');
    addTearDown(() => docsDir.delete(recursive: true));
    final source = File('${docsDir.path}/gallery_pick.jpg');
    await source.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

    final repo = MemoriesRepository(
      store: LocalDemoStore(prefs: prefs, documentsDir: docsDir),
    );
    final photo = await repo.addGalleryPhoto(_tripId, XFile(source.path));
    expect(photo.imagePath, startsWith('user_media/'));
    expect(photo.imagePath, isNot(contains(docsDir.path)));
    expect(
      await File('${docsDir.path}/${photo.imagePath}').exists(),
      isTrue,
      reason: 'file ảnh phải được copy vào user_media/',
    );

    // Repository mới đọc lại từ prefs (mở lại app) vẫn thấy ảnh.
    final reopened = MemoriesRepository(
      store: LocalDemoStore(prefs: prefs, documentsDir: docsDir),
    );
    final data = await reopened.load(_tripId);
    expect(data.photos.any((p) => p.id == photo.id), isTrue);
    final stored = _storedItems(prefs).singleWhere((e) => e['id'] == photo.id);
    expect(stored['imagePath'], photo.imagePath);
  });

  for (final size in [const Size(320, 700), const Size(360, 800)]) {
    for (final dark in [false, true]) {
      testWidgets('không tràn ${size.width.toInt()}x${size.height.toInt()} '
          '${dark ? 'Dark' : 'Light'} (kể cả sheet ảnh mẫu)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        await SharedPreferences.getInstance();
        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(_app(container, dark: dark));
        await _pumpSteps(tester);
        expect(tester.takeException(), isNull);

        // Cuộn xuống cuối checklist.
        await tester.drag(find.byType(ListView), const Offset(0, -900));
        await _pumpSteps(tester, 3);
        expect(find.text('Ghi chú chuyến đi'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Sheet chọn ảnh + lưới ảnh mẫu ở cùng cỡ màn (cuộn ngược lên
        // đầu trước, ListView lazy đã gỡ nút khỏi cây khi cuộn xuống).
        await tester.drag(find.byType(ListView), const Offset(0, 1200));
        await _pumpSteps(tester, 3);
        final addPhoto = find.byKey(const ValueKey('memories_add_photo'));
        await tester.ensureVisible(addPhoto);
        await _pumpSteps(tester, 2);
        await tester.tap(addPhoto);
        await _pumpSteps(tester, 3);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('memories_pick_sample')));
        await _pumpSteps(tester, 3);
        expect(
          find.byKey(const ValueKey('memories_sample_confirm')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
