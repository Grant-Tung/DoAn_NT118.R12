import 'package:dio/dio.dart';

/// Content-Type cho file upload theo đuôi tên file.
///
/// BẮT BUỘC vì Dio mặc định gửi `application/octet-stream` khi không
/// truyền `contentType` (dio 5.11 `multipart_file.dart`) — server từ chối
/// mọi file không phải ảnh/video/âm thanh (415) nên upload thật từ app
/// (image_picker chỉ trả ảnh) sẽ rớt hết nếu không gắn type đúng ở đây.
/// Đuôi lạ -> null (giữ hành vi mặc định của Dio, để server quyết định).
DioMediaType? uploadContentType(String filename) {
  final ext = filename.split('.').last.toLowerCase();
  return switch (ext) {
    'jpg' || 'jpeg' => DioMediaType('image', 'jpeg'),
    'png' => DioMediaType('image', 'png'),
    'webp' => DioMediaType('image', 'webp'),
    'gif' => DioMediaType('image', 'gif'),
    'heic' => DioMediaType('image', 'heic'),
    'heif' => DioMediaType('image', 'heif'),
    'mp4' => DioMediaType('video', 'mp4'),
    'mov' => DioMediaType('video', 'quicktime'),
    'mp3' => DioMediaType('audio', 'mpeg'),
    'm4a' => DioMediaType('audio', 'x-m4a'),
    'wav' => DioMediaType('audio', 'wav'),
    'ogg' => DioMediaType('audio', 'ogg'),
    _ => null,
  };
}
