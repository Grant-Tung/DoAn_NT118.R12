import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';

/// Test kho lưu dữ liệu demo trên máy: lưu/đọc, gộp dữ liệu mẫu với dữ
/// liệu người dùng tạo, copy ảnh và đặt lại toàn bộ dữ liệu demo.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late SharedPreferences prefs;
  late LocalDemoStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    tempDir = await Directory.systemTemp.createTemp('local_demo_store_');
    store = LocalDemoStore(prefs: prefs, documentsDir: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('đọc/ghi danh sách', () {
    test('ghi rồi đọc lại ra đúng dữ liệu', () async {
      final items = [
        {'id': 'usr_1', 'title': 'Đi Huế', 'budget': 3000000},
        {
          'id': 'usr_2',
          'title': 'Đi Đà Lạt',
          'tags': ['ăn đêm', 'cà phê'],
        },
      ];
      await store.writeList(LocalDemoStore.tripsKey, items);

      expect(await store.readList(LocalDemoStore.tripsKey), items);
    });

    test('chưa có dữ liệu thì đọc ra danh sách rỗng', () async {
      expect(await store.readList(LocalDemoStore.postsKey), isEmpty);
    });

    test('JSON hỏng thì đọc ra danh sách rỗng, không ném lỗi', () async {
      await prefs.setString(LocalDemoStore.tripsKey, 'không phải json {{{');
      expect(await store.readList(LocalDemoStore.tripsKey), isEmpty);

      await prefs.setString(LocalDemoStore.tripsKey, '{"id": "usr_1"}');
      expect(await store.readList(LocalDemoStore.tripsKey), isEmpty);
    });

    test('các key đều bắt đầu bằng tiền tố tp_v1_', () {
      const keys = [
        LocalDemoStore.tripsKey,
        LocalDemoStore.postsKey,
        LocalDemoStore.reviewsKey,
        LocalDemoStore.savedKey,
        LocalDemoStore.messagesKey,
        LocalDemoStore.memoriesKey,
        LocalDemoStore.bookingsKey,
        LocalDemoStore.notificationsReadKey,
      ];
      for (final key in keys) {
        expect(key, startsWith(LocalDemoStore.keyPrefix));
      }
      expect(keys.toSet(), hasLength(keys.length));
    });
  });

  group('upsert', () {
    test('thêm mới vào cuối, trùng id thì thay tại chỗ', () async {
      await store.upsert(LocalDemoStore.tripsKey, {'id': 'usr_1', 'n': 1});
      await store.upsert(LocalDemoStore.tripsKey, {'id': 'usr_2', 'n': 2});
      await store.upsert(LocalDemoStore.tripsKey, {'id': 'usr_1', 'n': 99});

      final items = await store.readList(LocalDemoStore.tripsKey);
      expect(items, [
        {'id': 'usr_1', 'n': 99},
        {'id': 'usr_2', 'n': 2},
      ]);
    });
  });

  group('gộp dữ liệu mẫu và dữ liệu người dùng', () {
    final seed = [
      {'id': 'seed_hue', 'title': 'Huế 3N2Đ'},
      {'id': 'seed_dalat', 'title': 'Đà Lạt 2N1Đ'},
    ];

    test('mẫu đứng trước, mục người dùng tạo đứng sau', () async {
      await store.upsert(LocalDemoStore.tripsKey, {
        'id': 'usr_1',
        'title': 'Chuyến của tôi',
      });

      final result = await store.merged(LocalDemoStore.tripsKey, seed);
      expect(result.map((e) => e['id']), ['seed_hue', 'seed_dalat', 'usr_1']);
    });

    test('mục mẫu đã ẩn thì không hiện nữa', () async {
      await store.hideSeed(LocalDemoStore.tripsKey, 'seed_hue');

      expect(await store.hiddenSeedIds(LocalDemoStore.tripsKey), {'seed_hue'});
      final result = await store.merged(LocalDemoStore.tripsKey, seed);
      expect(result.map((e) => e['id']), ['seed_dalat']);
    });

    test('bản người dùng sửa thắng khi trùng id, giữ vị trí của mẫu', () async {
      await store.upsert(LocalDemoStore.tripsKey, {
        'id': 'seed_hue',
        'title': 'Huế (đã sửa)',
      });
      await store.upsert(LocalDemoStore.tripsKey, {
        'id': 'usr_1',
        'title': 'Chuyến của tôi',
      });

      final result = await store.merged(LocalDemoStore.tripsKey, seed);
      expect(result.map((e) => e['id']), ['seed_hue', 'seed_dalat', 'usr_1']);
      expect(result.first['title'], 'Huế (đã sửa)');
    });
  });

  group('xóa theo id', () {
    test('id usr_ bị xóa khỏi danh sách đã lưu', () async {
      await store.writeList(LocalDemoStore.postsKey, [
        {'id': 'usr_1', 'text': 'bài 1'},
        {'id': 'usr_2', 'text': 'bài 2'},
      ]);

      await store.removeById(LocalDemoStore.postsKey, 'usr_1');

      final items = await store.readList(LocalDemoStore.postsKey);
      expect(items.map((e) => e['id']), ['usr_2']);
    });

    test('id seed_ bị ẩn khỏi danh sách gộp', () async {
      await store.removeById(LocalDemoStore.tripsKey, 'seed_hue');

      expect(
        await store.hiddenSeedIds(LocalDemoStore.tripsKey),
        contains('seed_hue'),
      );
      final result = await store.merged(LocalDemoStore.tripsKey, [
        {'id': 'seed_hue', 'title': 'Huế 3N2Đ'},
        {'id': 'seed_dalat', 'title': 'Đà Lạt 2N1Đ'},
      ]);
      expect(result.map((e) => e['id']), ['seed_dalat']);
    });

    test('xóa mục mẫu đã sửa thì bản sửa cũng mất theo', () async {
      await store.upsert(LocalDemoStore.tripsKey, {
        'id': 'seed_hue',
        'title': 'Huế (đã sửa)',
      });

      await store.removeById(LocalDemoStore.tripsKey, 'seed_hue');

      final result = await store.merged(LocalDemoStore.tripsKey, [
        {'id': 'seed_hue', 'title': 'Huế 3N2Đ'},
      ]);
      expect(result, isEmpty);
    });
  });

  group('ảnh người dùng chọn', () {
    test('copy thành file thật, trả đường dẫn tương đối', () async {
      final source = File('${tempDir.path}/anh_goc.jpg');
      await source.writeAsBytes([1, 2, 3, 4, 5]);

      final relative = await store.saveLocalMedia(XFile(source.path));

      expect(relative, startsWith('user_media/'));
      expect(relative, endsWith('.jpg'));
      expect(relative, isNot(startsWith('/')));

      final resolved = await store.resolveMedia(relative);
      expect(await resolved.exists(), isTrue);
      expect(await resolved.readAsBytes(), [1, 2, 3, 4, 5]);
      // File gốc vẫn còn, đây là copy chứ không phải di chuyển.
      expect(await source.exists(), isTrue);
    });

    test('lưu nhiều ảnh liên tiếp không trùng tên file', () async {
      final source = File('${tempDir.path}/anh_goc.jpg');
      await source.writeAsBytes([9, 9, 9]);

      final paths = <String>{};
      for (var i = 0; i < 5; i++) {
        paths.add(await store.saveLocalMedia(XFile(source.path)));
      }
      expect(paths, hasLength(5));
    });
  });

  group('đặt lại dữ liệu demo', () {
    test('xóa sạch key tp_v1_ và thư mục user_media', () async {
      await store.writeList(LocalDemoStore.tripsKey, [
        {'id': 'usr_1', 'title': 'Chuyến của tôi'},
      ]);
      await store.hideSeed(LocalDemoStore.tripsKey, 'seed_hue');
      await store.writeList(LocalDemoStore.postsKey, [
        {'id': 'usr_2', 'text': 'bài viết'},
      ]);
      // Cài đặt không thuộc dữ liệu demo phải được giữ lại.
      await prefs.setString('theme_mode', 'dark');

      final source = File('${tempDir.path}/anh_goc.jpg');
      await source.writeAsBytes([1, 2, 3]);
      final relative = await store.saveLocalMedia(XFile(source.path));
      expect(await (await store.resolveMedia(relative)).exists(), isTrue);

      await store.resetAllDemoData();

      expect(
        prefs.getKeys().where((k) => k.startsWith(LocalDemoStore.keyPrefix)),
        isEmpty,
      );
      expect(prefs.getString('theme_mode'), 'dark');
      expect(await store.readList(LocalDemoStore.tripsKey), isEmpty);
      expect(await store.hiddenSeedIds(LocalDemoStore.tripsKey), isEmpty);
      expect(await Directory('${tempDir.path}/user_media').exists(), isFalse);

      // Sau khi đặt lại, dữ liệu mẫu hiện đầy đủ như ban đầu.
      final result = await store.merged(LocalDemoStore.tripsKey, [
        {'id': 'seed_hue', 'title': 'Huế 3N2Đ'},
      ]);
      expect(result.map((e) => e['id']), ['seed_hue']);
    });

    test('đặt lại khi chưa có thư mục ảnh cũng không lỗi', () async {
      await store.resetAllDemoData();
      await store.resetAllDemoData();
      expect(await store.readList(LocalDemoStore.tripsKey), isEmpty);
    });
  });

  group('sinh id người dùng', () {
    test('bắt đầu bằng usr_ và không trùng nhau', () {
      final ids = {for (var i = 0; i < 200; i++) LocalDemoStore.newUserId()};
      expect(ids, hasLength(200));
      for (final id in ids) {
        expect(id, startsWith('usr_'));
      }
    });
  });
}
