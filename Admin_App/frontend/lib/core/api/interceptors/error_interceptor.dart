import 'package:dio/dio.dart';

class ErrorInterceptor extends Interceptor {
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    // Handle the standard 200 OK wrapper if necessary.
    // However, Dio already passed it through. Let the service layer evaluate `success: true`.
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response != null) {
      final data = err.response!.data;
      final status = err.response!.statusCode;

      String? message;
      if (data is Map<String, dynamic>) {
        // Our standard envelope: { success: false, error: { message } }
        if (data['success'] == false) {
          final error = data['error'];
          final rawMessage = (error is Map<String, dynamic>) ? error['message'] : null;
          if (rawMessage is List) {
            message = rawMessage.join('\n');
          } else if (rawMessage != null) {
            message = rawMessage.toString();
          }
        }

        // Nest common errors: { message: ..., error: ..., statusCode: ... }
        message ??= (data['message'] is List)
            ? (data['message'] as List).join('\n')
            : data['message']?.toString();

        // Fallback: { error: "..." }
        message ??= data['error']?.toString();
      } else if (data is String) {
        // HTML/plaintext error body
        message = data;
      }

      // Final fallback: include HTTP status if we have it
      final original = err.message?.trim();
      message ??= status != null ? 'Request failed ($status)' : 'Request failed';
      final merged = (original == null || original.isEmpty || original == message)
          ? message
          : '$message | $original';
      err = err.copyWith(message: merged);
    }
    super.onError(err, handler);
  }
}




