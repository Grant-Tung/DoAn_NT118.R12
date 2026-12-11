import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/config/app_config_models.dart';
import 'package:travelplanner/features/app_update/data/app_update_models.dart';
import 'package:travelplanner/features/moderation/data/moderation_repository.dart';
import 'package:travelplanner/features/moderation/data/report_models.dart';
import 'package:travelplanner/features/partner/data/partner_models.dart';
import 'package:travelplanner/features/partner/data/partner_repository.dart';
import 'package:travelplanner/features/subscription/data/subscription_models.dart';
import 'package:travelplanner/features/subscription/data/subscription_repository.dart';

void main() {
  group('compareVersions', () {
    test('bằng nhau (kể cả build metadata)', () {
      expect(compareVersions('1.0.0', '1.0.0'), 0);
      expect(compareVersions('1.0.0+1', '1.0.0'), 0);
      expect(compareVersions('1.0.0', '1.0.0+9'), 0);
    });

    test('nhỏ hơn / lớn hơn theo từng phần', () {
      expect(compareVersions('1.0.0', '1.0.1'), lessThan(0));
      expect(compareVersions('1.0.1', '1.0.0'), greaterThan(0));
      expect(compareVersions('1.9.9', '1.10.0'), lessThan(0));
      expect(compareVersions('2.0.0', '1.99.99'), greaterThan(0));
    });

    test('thiếu phần được tính là 0', () {
      expect(compareVersions('1.0', '1.0.0'), 0);
      expect(compareVersions('1', '1.0.1'), lessThan(0));
    });

    test('chuỗi không hợp lệ không crash', () {
      expect(compareVersions('', '1.0.0'), lessThan(0));
      expect(compareVersions('abc', '0.0.0'), 0);
    });
  });

  group('AppConfig.fromJson', () {
    test('parse đủ field', () {
      final config = AppConfig.fromJson({
        'minVersion': '1.0.0',
        'features': {'aiTrip': true, 'marketplace': false},
        'announcement': 'Bảo trì đêm nay',
      });
      expect(config.minVersion, '1.0.0');
      expect(config.isFeatureEnabled('aiTrip'), isTrue);
      expect(config.isFeatureEnabled('marketplace'), isFalse);
      expect(config.hasAnnouncement, isTrue);
    });

    test('chịu được field thiếu/null, flag lạ mặc định bật', () {
      final config = AppConfig.fromJson({});
      expect(config.minVersion, '');
      expect(config.isFeatureEnabled('aiTrip'), isTrue);
      expect(config.hasAnnouncement, isFalse);
      final config2 = AppConfig.fromJson({
        'features': {'quests': 'yes'},
      });
      // Giá trị không phải bool bị bỏ qua → mặc định bật.
      expect(config2.isFeatureEnabled('quests'), isTrue);
    });
  });

  group('PartnerProfile.fromJson', () {
    test('parse + nhãn trạng thái', () {
      final pending = PartnerProfile.fromJson({
        'id': 'p1',
        'userId': 'u1',
        'organization': 'Tour Hà Nội',
        'status': 'pending',
      });
      expect(pending.isPending, isTrue);
      expect(pending.statusLabel, 'Đang chờ duyệt');

      final approved = PartnerProfile.fromJson({
        'id': 'p2',
        'userId': 'u1',
        'organization': 'Tour Hà Nội',
        'status': 'approved',
      });
      expect(approved.isApproved, isTrue);
      expect(approved.statusLabel, 'Đã duyệt');
    });

    test('chịu được field thiếu', () {
      final profile = PartnerProfile.fromJson({});
      expect(profile.id, '');
      expect(profile.statusLabel, 'Chưa đăng ký');
    });

    test('PartnerActivity.priceLabel', () {
      const free = PartnerActivity(id: 'a1', priceMinor: 0);
      expect(free.priceLabel, 'Miễn phí');
      const paid = PartnerActivity(id: 'a2', priceMinor: 250000);
      expect(paid.priceLabel, '250.000 VND');
    });
  });

  group('SubscriptionSummary.fromJson', () {
    test('parse gói PRO', () {
      final summary = SubscriptionSummary.fromJson({
        'isPro': true,
        'proUntil': '2027-01-05T00:00:00Z',
        'proDaysLeft': 31,
      });
      expect(summary.isPro, isTrue);
      expect(summary.proDaysLeft, 31);
      expect(summary.statusLabel, 'PRO · còn 31 ngày');
    });

    test('mặc định miễn phí khi thiếu field', () {
      final summary = SubscriptionSummary.fromJson({});
      expect(summary.isPro, isFalse);
      expect(summary.statusLabel, 'Miễn phí');
    });
  });

  group('SubmittedReport JSON', () {
    test('round-trip giữ nguyên dữ liệu', () {
      final report = SubmittedReport(
        id: 'rep_1',
        targetType: 'post',
        targetId: 'post_1',
        targetLabel: 'Bài đăng mẫu',
        reason: 'spam',
        detail: 'Quảng cáo lặp lại',
        createdAt: DateTime(2026, 12, 5, 16, 0),
      );
      final restored = SubmittedReport.fromJson(report.toJson());
      expect(restored.id, 'rep_1');
      expect(restored.targetType, 'post');
      expect(restored.reasonLabel, 'Spam / quảng cáo');
      expect(restored.detail, 'Quảng cáo lặp lại');
    });
  });

  group('MockPartnerRepository', () {
    test('chưa đăng ký → null; gửi đăng ký → pending', () async {
      final repo = MockPartnerRepository();
      expect(await repo.getProfile(), isNull);
      final profile = await repo.submitOnboarding(
        organization: 'Tour Hà Nội',
        data: {'phone': '0901234567'},
      );
      expect(profile.status, 'pending');
      expect(profile.organization, 'Tour Hà Nội');
      expect((await repo.getProfile())?.organization, 'Tour Hà Nội');
    });

    test('đăng ký 2 lần → lỗi', () async {
      final repo = MockPartnerRepository();
      await repo.submitOnboarding(organization: 'A');
      expect(
        () => repo.submitOnboarding(organization: 'B'),
        throwsException,
      );
    });

    test('tạo hoạt động thêm vào đầu danh sách', () async {
      final repo = MockPartnerRepository();
      final before = (await repo.listActivities()).length;
      final item = await repo.createActivity(
        title: 'Tour mới',
        city: 'Đà Lạt',
        priceMinor: 100000,
      );
      expect(item.title, 'Tour mới');
      final after = await repo.listActivities();
      expect(after.length, before + 1);
      expect(after.first.id, item.id);
    });

    test('redeem đơn rỗng → lỗi', () async {
      final repo = MockPartnerRepository();
      expect(() => repo.redeemOrder('  '), throwsException);
    });
  });

  group('MockSubscriptionRepository', () {
    test('mặc định miễn phí', () async {
      final repo = MockSubscriptionRepository();
      final summary = await repo.getSubscription();
      expect(summary.isPro, isFalse);
    });
  });

  group('MockModerationRepository', () {
    test('gửi + lưu + liệt kê báo cáo', () async {
      final repo = MockModerationRepository();
      expect(await repo.listMyReports(), isEmpty);
      await repo.submitReport(
        targetType: 'post',
        targetId: 'post_1',
        reason: 'spam',
      );
      await repo.saveMyReport(
        SubmittedReport(
          id: 'rep_1',
          targetType: 'post',
          targetId: 'post_1',
          reason: 'spam',
          createdAt: DateTime(2026, 12, 5),
        ),
      );
      final list = await repo.listMyReports();
      expect(list.length, 1);
      expect(list.first.reasonLabel, 'Spam / quảng cáo');
    });
  });
}
