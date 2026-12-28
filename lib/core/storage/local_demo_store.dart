import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kho lưu dữ liệu demo ngay trên máy.
///
/// Dữ liệu mẫu (id `seed_...`) nằm sẵn trong code, dữ liệu người dùng tạo
/// (id `usr_...`) lưu dạng JSON trong SharedPreferences. Xóa một mục mẫu
/// thì chỉ ghi id của nó vào danh sách ẩn, không sửa dữ liệu mẫu gốc.
/// Ảnh người dùng chọn được copy thành file thật trong thư mục
/// `user_media/`, JSON chỉ giữ đường dẫn tương đối cho nhẹ.
class LocalDemoStore {
  LocalDemoStore({SharedPreferences? prefs, Directory? documentsDir})
    : _prefs = prefs,
      _documentsDir = documentsDir;

  static const String tripsKey = 'tp_v1_trips';
  /// Kho chuyến đi dùng chung giữa các tài khoản trên cùng thiết bị
  /// (để khi tài khoản A tạo/mời hoặc tài khoản B nhập mã mời, cả nhóm
  /// đều nhìn thấy chuyến đi và phòng chat nhóm).
  static const String sharedTripsKey = 'tp_v1_shared_trips';
  static const String postsKey = 'tp_v1_posts';
  static const String reviewsKey = 'tp_v1_reviews';
  static const String savedKey = 'tp_v1_saved';
  static const String savedCategoriesKey = 'tp_v1_saved_categories';
  static const String messagesKey = 'tp_v1_messages';
  static const String memoriesKey = 'tp_v1_memories';
  static const String bookingsKey = 'tp_v1_bookings';
  static const String notificationsReadKey = 'tp_v1_notifications_read';

  /// Tiền tố chung của mọi key demo, dùng khi đặt lại dữ liệu.
  static const String keyPrefix = 'tp_v1_';

  /// Scope tài khoản đang đăng nhập để tách dữ liệu local (chuyến đi,
  /// tin nhắn, bài viết, đánh giá) giữa các tài khoản (vd tung vs kimdidau).
  static String? activeUserScope;
  static String activeUserDisplayName = 'Công Tùng';

  static bool get isDefaultDemoAccount {
    final s = activeUserScope?.trim().toLowerCase() ?? '';
    return s.isEmpty ||
        s == 'default' ||
        s == 'tung' ||
        s == 'u_congtung' ||
        s == 'congtung.di';
  }

  static void setActiveUser({
    String? userId,
    String? username,
    String? displayName,
  }) {
    final raw = (username != null && username.trim().isNotEmpty)
        ? username.trim().toLowerCase()
        : (userId != null && userId.trim().isNotEmpty)
        ? userId.trim().toLowerCase()
        : null;
    activeUserScope = raw;
    activeUserDisplayName =
        (displayName != null && displayName.trim().isNotEmpty)
        ? displayName.trim()
        : 'Công Tùng';
  }

  String _scopedKey(String key) {
    if (key == sharedTripsKey) return key;
    if (isDefaultDemoAccount) return key;
    final clean = activeUserScope!.replaceAll(RegExp(r'[^a-z0-9_]+'), '_');
    return '${key}__$clean';
  }

  static const String _mediaDirName = 'user_media';

  SharedPreferences? _prefs;
  Directory? _documentsDir;

  /// Instance SharedPreferences đã mở sẵn ở main() trước frame đầu.
  /// Mọi LocalDemoStore() tạo rải rác trong app dùng chung instance này
  /// thay vì gọi lại plugin (chậm/lỗi tạm thời lúc khởi động lạnh từng
  /// làm dữ liệu local trông như biến mất).
  static SharedPreferences? sharedInstance;

  /// Lấy SharedPreferences, trả null nếu nền tảng không có sẵn (vd test
  /// không mock plugin, MissingPluginException). Khi đó các hàm đọc trả
  /// rỗng, hàm ghi thành no-op: app vẫn chạy bằng dữ liệu mẫu trong
  /// code, chỉ là thay đổi không được lưu lại. Không ghi nhớ lần lỗi để
  /// lần gọi sau vẫn thử lại được.
  Future<SharedPreferences?> _tryPrefs() async {
    if (_prefs != null) return _prefs;
    if (sharedInstance != null) return _prefs = sharedInstance;
    try {
      // Giới hạn chờ: plugin treo (vd test không mock) thì coi như không
      // có prefs thay vì kẹt màn hình ở trạng thái tải mãi.
      return _prefs = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 400),
      );
    } catch (_) {
      return null;
    }
  }

  Future<Directory> _getDocumentsDir() async =>
      _documentsDir ??= await getApplicationDocumentsDirectory();

  /// Đọc danh sách đã lưu ở [key]. Chưa có dữ liệu hoặc JSON hỏng thì
  /// trả danh sách rỗng chứ không ném lỗi, app vẫn mở bình thường.
  Future<List<Map<String, dynamic>>> readList(String key) async {
    return await _readListOrNull(key) ?? [];
  }

  /// Như [readList] nhưng phân biệt được "không đọc được prefs" (null)
  /// với "chưa có dữ liệu" (rỗng). Đường ghi dựa vào đây để không ghi
  /// đè mất dữ liệu cũ khi đọc lỗi tạm thời.
  Future<List<Map<String, dynamic>>?> _readListOrNull(String key) async {
    final prefs = await _tryPrefs();
    if (prefs == null) return null;
    try {
      final raw = prefs.getString(_scopedKey(key));
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final item in decoded)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
    } catch (_) {
      return null;
    }
  }

  /// Ghi đè toàn bộ danh sách ở [key] dạng chuỗi JSON.
  Future<void> writeList(String key, List<Map<String, dynamic>> items) async {
    final prefs = await _tryPrefs();
    if (prefs == null) return; // Không có prefs thì bỏ qua, không throw.
    try {
      await prefs.setString(_scopedKey(key), jsonEncode(items));
    } catch (_) {
      // Ghi lỗi (plugin thiếu/hỏng) cũng bỏ qua như trên.
    }
  }

  /// Thêm mới hoặc cập nhật một mục theo `item['id']`: trùng id thì thay
  /// ngay tại vị trí cũ, chưa có thì thêm vào cuối danh sách.
  Future<void> upsert(String key, Map<String, dynamic> item) async {
    // Đọc không được thì bỏ qua lần ghi này: ghi danh sách chỉ có 1 mục
    // mới lên trên dữ liệu cũ chưa đọc được là mất sạch dữ liệu local.
    final items = await _readListOrNull(key);
    if (items == null) return;
    final index = items.indexWhere((e) => e['id'] == item['id']);
    if (index >= 0) {
      items[index] = item;
    } else {
      items.add(item);
    }
    await writeList(key, items);
  }

  /// Xóa một mục theo id. Mục người dùng tạo thì xóa khỏi danh sách đã
  /// lưu; mục mẫu thì ghi vào danh sách ẩn (và gỡ luôn bản đã sửa của nó
  /// nếu có, tránh xóa xong vẫn còn hiện lại).
  Future<void> removeById(String key, String id) async {
    final items = await _readListOrNull(key);
    if (items == null) return;
    final before = items.length;
    items.removeWhere((e) => e['id'] == id);
    if (items.length != before) {
      await writeList(key, items);
    }
    if (id.startsWith('seed_')) {
      await hideSeed(key, id);
    }
  }

  /// Các id mẫu đã bị ẩn ở [key].
  Future<Set<String>> hiddenSeedIds(String key) async {
    final prefs = await _tryPrefs();
    if (prefs == null) return {};
    try {
      final raw = prefs.getString('${_scopedKey(key)}_hidden');
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! List) return {};
      return {
        for (final id in decoded)
          if (id is String) id,
      };
    } catch (_) {
      return {};
    }
  }

  /// Ẩn một mục mẫu khỏi danh sách hiển thị.
  Future<void> hideSeed(String key, String seedId) async {
    final hidden = await hiddenSeedIds(key);
    if (!hidden.add(seedId)) return;
    final prefs = await _tryPrefs();
    if (prefs == null) return; // Không có prefs thì bỏ qua, không throw.
    try {
      await prefs.setString('${_scopedKey(key)}_hidden', jsonEncode(hidden.toList()));
    } catch (_) {
      // Ghi lỗi cũng bỏ qua, mục mẫu vẫn hiện như chưa ẩn.
    }
  }

  /// Gộp dữ liệu mẫu với dữ liệu đã lưu để hiển thị: mẫu đứng trước
  /// (bỏ qua mục đã ẩn), mục người dùng tạo đứng sau. Nếu người dùng đã
  /// sửa một mục mẫu (trùng id) thì bản đã sửa thắng, giữ nguyên vị trí.
  Future<List<Map<String, dynamic>>> merged(
    String key,
    List<Map<String, dynamic>> seedItems,
  ) async {
    final hidden = await hiddenSeedIds(key);
    final result = <Map<String, dynamic>>[
      for (final seed in seedItems)
        if (!hidden.contains(seed['id'])) Map<String, dynamic>.from(seed),
    ];
    for (final item in await readList(key)) {
      final index = result.indexWhere((e) => e['id'] == item['id']);
      if (index >= 0) {
        result[index] = item;
      } else {
        result.add(item);
      }
    }
    return result;
  }

  static int _lastIdMs = 0;
  static int _idCounter = 0;

  /// Sinh id cho dữ liệu người dùng tạo, dạng `usr_<epochMs>`. Tạo nhiều
  /// id trong cùng một mili-giây thì gắn thêm số đếm để không trùng nhau.
  static String newUserId() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs > _lastIdMs) {
      _lastIdMs = nowMs;
      _idCounter = 0;
      return 'usr_$nowMs';
    }
    _idCounter++;
    return 'usr_${_lastIdMs}_$_idCounter';
  }

  /// Copy ảnh người dùng chọn vào thư mục `user_media/` trong thư mục
  /// tài liệu của app, trả về đường dẫn tương đối kiểu
  /// `user_media/<tên file>.jpg` để lưu vào JSON.
  Future<String> saveLocalMedia(XFile file) async {
    final docs = await _getDocumentsDir();
    final mediaDir = Directory('${docs.path}/$_mediaDirName');
    await mediaDir.create(recursive: true);

    final random = Random();
    late File dest;
    do {
      final name =
          '${DateTime.now().millisecondsSinceEpoch}_'
          '${random.nextInt(0x7fffffff).toRadixString(16)}.jpg';
      dest = File('${mediaDir.path}/$name');
    } while (await dest.exists());

    await File(file.path).copy(dest.path);
    return '$_mediaDirName/${dest.uri.pathSegments.last}';
  }

  /// Đổi đường dẫn tương đối đã lưu thành file thật trên máy.
  Future<File> resolveMedia(String relativePath) async {
    final docs = await _getDocumentsDir();
    final clean = relativePath.replaceFirst(RegExp(r'^/+'), '');
    return File('${docs.path}/$clean');
  }

  /// Đặt lại dữ liệu demo: xóa mọi key bắt đầu bằng `tp_v1_` (gồm cả
  /// danh sách ẩn) và thư mục `user_media/`. Các cài đặt khác của app
  /// như giao diện, ngôn ngữ thì giữ nguyên.
  Future<void> resetAllDemoData() async {
    // Hai phần xóa độc lập nhau: prefs không khả dụng thì vẫn xóa được
    // thư mục ảnh và ngược lại, không phần nào làm cả hàm throw.
    final prefs = await _tryPrefs();
    if (prefs != null) {
      try {
        final demoKeys = prefs
            .getKeys()
            .where((k) => k.startsWith(keyPrefix))
            .toList();
        for (final key in demoKeys) {
          await prefs.remove(key);
        }
      } catch (_) {
        // Bỏ qua, vẫn tiếp tục xóa thư mục ảnh bên dưới.
      }
    }

    try {
      final docs = await _getDocumentsDir();
      final mediaDir = Directory('${docs.path}/$_mediaDirName');
      if (await mediaDir.exists()) {
        await mediaDir.delete(recursive: true);
      }
    } catch (_) {
      // Không lấy được thư mục tài liệu (vd test thiếu plugin) thì thôi.
    }
  }
}
