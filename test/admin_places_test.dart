import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/features/admin_places/application/admin_places_provider.dart';
import 'package:travelplanner/features/admin_places/data/admin_places_repository.dart';
import 'package:travelplanner/features/admin_places/presentation/admin_places_screen.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/explore/data/explore_models.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._user);

  final User? _user;

  @override
  AuthState build() => AuthState(user: _user);
}

User _user({String role = 'user'}) => User(
  id: 'u1',
  email: 'a@demo.local',
  displayName: 'Demo',
  username: 'demo',
  role: role,
);

Widget _wrap(Widget child, {User? user}) {
  return ProviderScope(
    overrides: [authProvider.overrideWith(() => _FakeAuthNotifier(user))],
    child: MaterialApp(home: child),
  );
}

void main() {
  group('User role / isAdmin', () {
    test('UserDto parse role admin -> isAdmin true', () {
      final user = UserDto.fromJson({
        'id': 'u1',
        'username': 'admin_demo',
        'role': 'admin',
      }).toDomain();
      expect(user.role, 'admin');
      expect(user.isAdmin, isTrue);
    });

    test('Thiếu role -> mặc định user, isAdmin false', () {
      final user = UserDto.fromJson({'id': 'u1', 'username': 'tung'});
      expect(user.role, 'user');
      expect(user.isAdmin, isFalse);
      expect(_user(role: 'user').isAdmin, isFalse);
    });
  });

  group('PlaceSummary parse server', () {
    test('Đọc images + coverImage của server vào gallery/image', () {
      final place = PlaceSummary.fromJson({
        'id': 'hoan-kiem',
        'name': 'Hồ Hoàn Kiếm',
        'city': 'Hà Nội',
        'description': 'Mô tả server',
        'images': ['/uploads/a.jpg', '/uploads/b.jpg'],
        'coverImage': '/uploads/a.jpg',
      });
      expect(place.gallery, ['/uploads/a.jpg', '/uploads/b.jpg']);
      expect(place.image, '/uploads/a.jpg');
      expect(place.description, 'Mô tả server');
    });

    test('copyWith đổi description + gallery', () {
      const place = PlaceSummary(
        id: 'p1',
        name: 'A',
        city: 'Hà Nội',
        category: 'Tham quan',
        address: '',
        rating: 4.5,
        reviewCount: 1,
        lat: 0,
        lng: 0,
        openHours: 'Cả ngày',
        description: 'cũ',
        accentColor: Colors.blue,
      );
      final updated = place.copyWith(
        description: 'mới',
        gallery: const ['x.jpg'],
      );
      expect(updated.description, 'mới');
      expect(updated.gallery, ['x.jpg']);
      expect(updated.name, 'A');
    });
  });

  group('MockAdminPlacesRepository', () {
    test('Tìm theo tên/thành phố, chuỗi rỗng trả tất cả', () async {
      final repo = MockAdminPlacesRepository();
      final found = await repo.searchPlaces('Hồ Hoàn');
      expect(found.map((p) => p.id), contains('p_hanoi_1'));
      final all = await repo.searchPlaces('');
      expect(all.length, greaterThan(5));
      expect(await repo.searchPlaces('không-có-địa-diểm-này'), isEmpty);
    });

    test('updatePlace đổi description + images trong store', () async {
      final repo = MockAdminPlacesRepository();
      final updated = await repo.updatePlace(
        placeId: 'p_hanoi_1',
        description: 'Mô tả admin mới',
        images: const ['/uploads/moi.jpg'],
      );
      expect(updated.description, 'Mô tả admin mới');
      expect(updated.gallery, ['/uploads/moi.jpg']);
      // Tìm lại vẫn thấy dữ liệu mới.
      final found = await repo.searchPlaces('Hoan Kiem');
      expect(found.first.description, 'Mô tả admin mới');
    });

    test('updatePlace id lạ -> throw', () async {
      final repo = MockAdminPlacesRepository();
      await expectLater(
        repo.updatePlace(placeId: 'khong-co', description: 'x'),
        throwsStateError,
      );
    });
  });

  group('AdminPlacesNotifier', () {
    test('search + updatePlace cập nhật state', () async {
      final repo = MockAdminPlacesRepository();
      final container = ProviderContainer(
        overrides: [
          adminPlacesRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(adminPlacesProvider.notifier);
      await notifier.search('Hồ Hoàn');
      expect(
        container.read(adminPlacesProvider).results.map((p) => p.id),
        contains('p_hanoi_1'),
      );
      final updated = await notifier.updatePlace(
        placeId: 'p_hanoi_1',
        description: 'Mô tả từ provider',
        images: const ['a.jpg', 'b.jpg'],
      );
      expect(updated?.description, 'Mô tả từ provider');
      expect(container.read(adminPlacesProvider).lastUpdated?.id, 'p_hanoi_1');
      expect(
        container
            .read(adminPlacesProvider)
            .results
            .firstWhere((p) => p.id == 'p_hanoi_1')
            .description,
        'Mô tả từ provider',
      );
      expect(container.read(adminPlacesProvider).isSaving, isFalse);
    });
  });

  group('AdminPlacesScreen gating', () {
    testWidgets('User thường chỉ thấy thông báo không có quyền', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const AdminPlacesScreen(), user: _user()));
      await tester.pumpAndSettle();
      expect(
        find.text('Chỉ tài khoản admin mới xem được mục này.'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('Admin thấy ô tìm kiếm + danh sách địa điểm', (tester) async {
      await tester.pumpWidget(
        _wrap(const AdminPlacesScreen(), user: _user(role: 'admin')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Tìm địa điểm theo tên, thành phố...'),
        findsOneWidget,
      );
      expect(find.text('Hoan Kiem Lake'), findsOneWidget);
    });
  });
}
