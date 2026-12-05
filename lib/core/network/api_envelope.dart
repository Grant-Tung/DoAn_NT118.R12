/// Envelope chuẩn theo `api_envelope.dart` trong đặc tả.
/// Lưu ý: dạng chính xác chưa xác nhận từ traffic thật, tự thiết kế theo chuẩn REST.
class ApiEnvelope<T> {
  const ApiEnvelope({
    required this.success,
    this.data,
    this.message,
    this.errorCode,
  });

  final bool success;
  final T? data;
  final String? message;
  final String? errorCode;

  factory ApiEnvelope.fromJson(
    Map<String, dynamic> json,
    T Function(Object? raw) fromJsonT,
  ) {
    return ApiEnvelope<T>(
      success: json['success'] as bool? ?? true,
      data: json.containsKey('data') && json['data'] != null
          ? fromJsonT(json['data'])
          : null,
      message: json['message'] as String?,
      errorCode: json['errorCode'] as String?,
    );
  }
}
