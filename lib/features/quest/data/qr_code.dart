/// Mã QR checkpoint của quest. Định dạng do app tự đặt (chưa có chuẩn
/// từ app gốc — ghi "Đã tự quyết" trong MEMORY.md):
/// `ondetour://quest/<questId>/checkpoint/<cpId>?answer=<đáp án>`
/// (đáp án nằm trong QR vì server kiểm tra `answer` của checkpoint —
/// xem backend `answer_quest_checkpoint`). Chấp nhận cả JSON
/// {"checkpointId": ..., "answer": ...} và mã checkpoint trần.
({String checkpointId, String? answer})? parseQuestQr(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final uri = Uri.tryParse(value);
  if (uri != null && uri.scheme == 'ondetour') {
    final segments = uri.pathSegments;
    final i = segments.indexOf('checkpoint');
    if (i >= 0 && i + 1 < segments.length) {
      return (
        checkpointId: segments[i + 1],
        answer: uri.queryParameters['answer'],
      );
    }
    if (segments.isNotEmpty) {
      return (checkpointId: segments.last, answer: null);
    }
  }
  if (value.startsWith('{')) {
    final cp = RegExp(r'"checkpoint_?[iI]d"\s*:\s*"([^"]+)"').firstMatch(value);
    final ans = RegExp(r'"answer"\s*:\s*"([^"]+)"').firstMatch(value);
    if (cp != null) {
      return (checkpointId: cp.group(1)!, answer: ans?.group(1));
    }
  }
  // Mã trần: cp1, cp2... hoặc bất kỳ chuỗi không chứa khoảng trắng.
  if (!value.contains(' ') && value.length <= 64) {
    return (checkpointId: value, answer: null);
  }
  return null;
}

/// Tạo nội dung QR cho 1 checkpoint (để in/chia sẻ khi dựng quest).
/// Đáp án được nhúng vào QR để quét là qua được checkpoint.
String buildQuestQr(String questId, String checkpointId, [String? answer]) {
  final base = 'ondetour://quest/$questId/checkpoint/$checkpointId';
  if (answer == null || answer.isEmpty) return base;
  return '$base?answer=${Uri.encodeComponent(answer)}';
}
