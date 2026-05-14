import 'dart:async';
import 'package:dio/dio.dart';
import '../../utils/storage_service.dart';
import '../../constants/error_codes.dart';
import '../api_endpoints.dart';

class AuthInterceptor extends Interceptor {
  final StorageService _storageService;
  final Dio _dio;
  Completer<bool>? _refreshCompleter;

  AuthInterceptor(this._storageService, this._dio);

  /// Public endpoints that must NOT include an Authorization header.
  static final _publicEndpoints = <String>{
    ApiEndpoints.register,
    ApiEndpoints.loginPassword,
    ApiEndpoints.otpVerify,
    ApiEndpoints.passwordResetRequest,
    ApiEndpoints.passwordResetVerify,
    ApiEndpoints.tenants,
    ApiEndpoints.tenantsValidate,
    // Vendor self-registration (unauthenticated)
    ApiEndpoints.vendorSelfRegister,
    ApiEndpoints.vendorRequestOtp,
    ApiEndpoints.vendorVerifyOtp,
    ApiEndpoints.vendorActivate,
    ApiEndpoints.vendorLogin,
    ApiEndpoints.adminLogin,
  };

  // ── Attach Bearer token ──────────────────────────────────────────

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (_isPublicEndpoint(options.path)) {
      return super.onRequest(options, handler);
    }

    if (options.path == ApiEndpoints.tokenRefresh) {
      // Token-refresh uses refresh_token in body; no bearer header.
      return super.onRequest(options, handler);
    }

    final token = await _storageService.getAccessToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    super.onRequest(options, handler);
  }

  // ── Handle 401 / 403 errors ──────────────────────────────────────

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final statusCode = err.response?.statusCode;
    final errorCode = _extractErrorCode(err);

    // ── 401 — Try refresh for all authenticated endpoints ──────────
    if (statusCode == 401 && err.requestOptions.path != ApiEndpoints.tokenRefresh) {
      final success = await _refreshTokenSingleFlight();
      if (success) {
        // Retry the original request with the new access token
        final token = await _storageService.getAccessToken();
        if (token != null) {
          final opts = err.requestOptions;
          opts.headers['Authorization'] = 'Bearer $token';
          try {
            final response = await _dio.fetch(opts);
            return handler.resolve(response);
          } catch (_) {
            return handler.next(err);
          }
        }
      }

      // Any failed refresh leaves us with an unusable session. Clear once to
      // break repeat-401 loops and let auth state redirect to login.
      if (errorCode == ErrorCodes.refreshTokenInvalid ||
          errorCode == ErrorCodes.refreshTokenReused ||
          !success) {
        await _storageService.clearAuthSession();
      }
    }

    // ── 403 — Account-level blocks → clear & redirect ──────────────
    if (statusCode == 403) {
      if (errorCode == ErrorCodes.accountSuspended ||
          errorCode == ErrorCodes.accountDeleted ||
          errorCode == ErrorCodes.accountDeactivated) {
        await _storageService.clearAuthSession();
        // AuthNotifier state change will trigger navigation to login.
      }
    }

    super.onError(err, handler);
  }

  // ── Helpers ──────────────────────────────────────────────────────

  String? _extractErrorCode(DioException err) {
    final data = err.response?.data;
    if (data is Map<String, dynamic> && data['success'] == false) {
      return data['error']?['code'] as String?;
    }
    return null;
  }

  bool _isPublicEndpoint(String rawPath) {
    String normalize(String path) {
      final parsedPath = Uri.tryParse(path)?.path ?? path;
      return parsedPath.endsWith('/') && parsedPath.length > 1
          ? parsedPath.substring(0, parsedPath.length - 1)
          : parsedPath;
    }

    final path = normalize(rawPath);
    for (final endpoint in _publicEndpoints) {
      final normalizedEndpoint = normalize(endpoint);
      if (path == normalizedEndpoint || path.startsWith('$normalizedEndpoint/')) {
        return true;
      }
    }
    return false;
  }

  Future<bool> _refreshTokenSingleFlight() async {
    if (_refreshCompleter != null) return _refreshCompleter!.future;
    final completer = Completer<bool>();
    _refreshCompleter = completer;
    try {
      completer.complete(await _refreshToken());
    } catch (_) {
      completer.complete(false);
    } finally {
      _refreshCompleter = null;
    }
    return completer.future;
  }

  Future<bool> _refreshToken() async {
    try {
      final refreshToken = await _storageService.getRefreshToken();
      if (refreshToken == null) return false;

      final response = await _dio.post(
        ApiEndpoints.tokenRefresh,
        data: {'refresh_token': refreshToken},
        options: Options(headers: {'Authorization': ''}), // bypass normal auth
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        final newAccess = response.data['data']['access_token'] as String;
        final newRefresh = response.data['data']['refresh_token'] as String;
        await _storageService.saveTokens(newAccess, newRefresh);
        return true;
      }
    } catch (_) {
      // refresh failed
    }
    return false;
  }
}




