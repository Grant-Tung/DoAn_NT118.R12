/// Chuẩn hóa handle/tên hiển thị thành slug cho route `/users/:id`.
///
/// Dữ liệu mẫu dùng vài handle ngắn khác slug hồ sơ công khai
/// (vd `@nhungoc`, `@maya.food`) nên các trường hợp đã biết được ánh xạ
/// về đúng slug; còn lại bỏ dấu tiếng Việt, khoảng trắng và ký tự lạ.
library;

/// Slug từ handle (ưu tiên) hoặc tên tác giả. Trả về `null` khi không
/// suy ra được slug (handle và tên đều rỗng/không có ký tự hợp lệ).
String? profileSlug({String? handle, String? name}) {
  final fromHandle = _slugFromHandle(handle);
  if (fromHandle != null) return fromHandle;
  return profileSlugFromName(name);
}

/// Slug từ tên hiển thị (người bình luận, người gửi tin nhắn).
///
/// Trả về `null` cho các tên không phải người dùng thật trong dữ liệu
/// mẫu (trợ lý Grunt, đối tác đặt chỗ) để nơi gọi không mở hồ sơ.
String? profileSlugFromName(String? name) {
  final normalized = _normalize(name);
  if (normalized.isEmpty) return null;
  if (normalized == 'grunt' ||
      normalized == 'ban' ||
      normalized.contains('melia') ||
      normalized.contains('vinpearl')) {
    return null;
  }
  return _knownSlugs[normalized] ?? normalized;
}

String? _slugFromHandle(String? handle) {
  if (handle == null) return null;
  var value = handle.trim().toLowerCase();
  if (value.startsWith('@')) value = value.substring(1);
  value = _stripDiacritics(value).replaceAll(RegExp(r'[^a-z0-9._]'), '');
  value = value.replaceAll(RegExp(r'^\.+|\.+$'), '');
  if (value.isEmpty) return null;
  return _knownSlugs[value] ?? value;
}

/// Ánh xạ các handle/tên đã biết về slug hồ sơ công khai.
const _knownSlugs = <String, String>{
  'kim': 'kimdidau',
  'nhungoc': 'nhungocnguyen',
  'maya.food': 'maya',
  'congtung': 'congtung.di',
};

/// Bỏ dấu, khoảng trắng và mọi ký tự không phải chữ/số.
String _normalize(String? value) {
  if (value == null) return '';
  return _stripDiacritics(value.trim().toLowerCase())
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
}

String _stripDiacritics(String value) {
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_diacriticBase[char] ?? char);
  }
  return buffer.toString();
}

const _diacriticGroups = <String, String>{
  'a': 'àáảãạăằắẳẵặâầấẩẫậ',
  'e': 'èéẻẽẹêềếểễệ',
  'i': 'ìíỉĩị',
  'o': 'òóỏõọôồốổỗộơờớởỡợ',
  'u': 'ùúủũụưừứửữự',
  'y': 'ỳýỷỹỵ',
  'd': 'đ',
};

final _diacriticBase = <String, String>{
  for (final entry in _diacriticGroups.entries)
    for (final rune in entry.value.runes) String.fromCharCode(rune): entry.key,
};
