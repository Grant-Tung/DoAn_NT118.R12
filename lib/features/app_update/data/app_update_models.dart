/// So sánh 2 chuỗi version dạng semver ("1.2.3", "1.0.0+1").
/// Trả về <0 khi [a] < [b], 0 khi bằng, >0 khi [a] > [b].
/// Bỏ qua phần build metadata sau '+' và hậu tố pre-release sau '-'.
/// Phần không phải số được tính là 0.
int compareVersions(String a, String b) {
  List<int> parts(String v) {
    final clean = v.split('+').first.split('-').first;
    return clean.split('.').map((p) => int.tryParse(p.trim()) ?? 0).toList();
  }

  final pa = parts(a);
  final pb = parts(b);
  final len = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < len; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

/// Kết quả kiểm tra cập nhật.
enum UpdateStatus {
  /// Phiên bản hiện tại >= minVersion của server.
  upToDate,

  /// Phiên bản hiện tại < minVersion → bắt buộc cập nhật.
  updateRequired,

  /// Chưa kiểm tra được (mất mạng / server lỗi).
  unknown,
}
