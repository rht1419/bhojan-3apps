import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../models/admin_vendor_models.dart';

class AdminVendorService {
  final ApiClient _api;

  AdminVendorService(this._api);

  /// GET /admin/vendors?status=all|active|pending|suspended
  Future<List<AdminVendor>> listVendors({String? status}) async {
    try {
      final response = await _api.get(
        ApiEndpoints.vendors,
        queryParameters: {
          if (status != null) 'status': status,
        },
      );
      final raw = response.data;
      final list = (raw is List ? raw : raw['data'] as List);
      return list.map((j) => AdminVendor.fromJson(j as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  /// POST /admin/vendors/:id/complete — Complete a self-registered vendor's profile
  Future<void> completeVendorRegistration(String vendorId, CompleteVendorRequest request) async {
    try {
      await _api.post('${ApiEndpoints.vendors}/$vendorId/complete', data: request.toJson());
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  /// Vendor detail helper.
  /// Backend does not expose GET /admin/vendors/:id, so we resolve from list.
  Future<AdminVendor> getVendor(String id) async {
    try {
      final vendors = await listVendors(status: 'all');
      return vendors.firstWhere((v) => v.id == id);
    } catch (e) {
      throw AdminVendorException(
        code: 'USER_NOT_FOUND',
        message: 'Vendor not found.',
      );
    }
  }

  /// EP-27: POST /admin/vendors — Create new vendor
  Future<void> createVendor(AdminCreateVendorRequest request) async {
    try {
      await _api.post(ApiEndpoints.vendors, data: request.toJson());
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  /// EP-28: POST /admin/vendors/:id/suspend
  Future<void> suspendVendor(String id, String reason) async {
    try {
      await _api.post(ApiEndpoints.vendorSuspend(id), data: {'reason': reason});
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  /// EP-29: POST /admin/vendors/:id/reactivate
  Future<void> reactivateVendor(String id, String reason) async {
    try {
      await _api.post(ApiEndpoints.vendorReactivate(id), data: {'reason': reason});
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  /// GET /admin/vendors/:id/documents
  Future<List<Map<String, dynamic>>> getVendorDocuments(String vendorId) async {
    try {
      final response = await _api.get(ApiEndpoints.adminVendorDocuments(vendorId));
      final raw = response.data;
      final list = raw is List ? raw : (raw['data'] as List? ?? []);
      return list.cast<Map<String, dynamic>>();
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  /// POST /admin/vendors/:id/documents/:docId/verify
  Future<void> verifyDocument(String vendorId, String docId, String action) async {
    try {
      await _api.post(
        ApiEndpoints.adminVendorDocumentVerify(vendorId, docId),
        data: {'action': action},
      );
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  /// GET /admin/vendors/:id/capacity
  Future<Map<String, dynamic>> getVendorCapacity(String vendorId) async {
    try {
      final response = await _api.get(ApiEndpoints.adminVendorCapacity(vendorId));
      final raw = response.data;
      final data = (raw is Map && raw['data'] != null) ? raw['data'] : raw;
      return {
        'accepts_orders': data['accepts_orders'] as bool? ?? true,
        'max_parallel': data['max_parallel'] as int?,
      };
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  /// PATCH /admin/vendors/:id/capacity
  Future<Map<String, dynamic>> overrideCapacity(
    String vendorId, {
    bool? acceptsOrders,
    int? maxParallel,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (acceptsOrders != null) body['accepts_orders'] = acceptsOrders;
      if (maxParallel != null) body['max_parallel'] = maxParallel;
      final response = await _api.patch(
        ApiEndpoints.adminVendorCapacity(vendorId),
        data: body,
      );
      final raw = response.data;
      final data = (raw is Map && raw['data'] != null) ? raw['data'] : raw;
      return {
        'accepts_orders': data['accepts_orders'] as bool? ?? true,
        'max_parallel': data['max_parallel'] as int?,
      };
    } on DioException catch (e) {
      throw _parseException(e);
    }
  }

  Exception _parseException(DioException e) {
    final data = e.response?.data;
    String code = 'NETWORK_ERROR';
    String message = 'Failed to connect to the server.';
    if (data != null && data is Map<String, dynamic> && data['error'] != null) {
      code = data['error']['code'] ?? code;
      message = data['error']['message'] ?? message;
    }
    return AdminVendorException(code: code, message: message);
  }
}

class AdminVendorSlotsService {
  final ApiClient _api;

  AdminVendorSlotsService(this._api);

  Future<Map<String, dynamic>> getSlots(String vendorId) async {
    final response = await _api.get(ApiEndpoints.adminVendorSlots(vendorId));
    final raw = response.data;
    final inner = (raw is Map && raw['success'] == true && raw['data'] != null)
        ? raw['data']
        : raw;
    if (inner is Map<String, dynamic>) return inner;
    return {'can_edit_slots': true, 'slots': <Map<String, dynamic>>[]};
  }

  Future<List<Map<String, dynamic>>> getCategories(String vendorId) async {
    final response = await _api.get(ApiEndpoints.adminVendorCategories(vendorId));
    final raw = response.data;
    final inner = (raw is Map && raw['success'] == true && raw['data'] != null)
        ? raw['data']
        : raw;
    final list = inner is List ? inner : (inner is Map ? (inner['data'] as List? ?? []) : []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> createSlot(
    String vendorId,
    Map<String, dynamic> data,
  ) async {
    final response = await _api.post(
      ApiEndpoints.adminVendorSlots(vendorId),
      data: data,
    );
    final raw = response.data;
    final inner = (raw is Map && raw['success'] == true && raw['data'] != null)
        ? raw['data']
        : raw;
    return Map<String, dynamic>.from(inner as Map);
  }

  Future<void> updateSlot(
    String vendorId,
    String slotId,
    Map<String, dynamic> data,
  ) async {
    await _api.dio.patch(
      ApiEndpoints.adminVendorSlotById(vendorId, slotId),
      data: data,
    );
  }

  Future<void> deleteSlot(String vendorId, String slotId) async {
    await _api.delete(ApiEndpoints.adminVendorSlotById(vendorId, slotId));
  }

  Future<void> setSlotAccess(String vendorId, bool canEdit) async {
    await _api.dio.patch(
      '/admin/vendors/$vendorId/slot-access',
      data: {'can_edit_slots': canEdit},
    );
  }
}

class AdminVendorException implements Exception {
  final String code;
  final String message;
  AdminVendorException({required this.code, required this.message});

  String get userMessage {
    switch (code) {
      case 'USER_ALREADY_EXISTS':
        return 'This phone or email is already registered.';
      case 'USER_NOT_FOUND':
        return 'Vendor not found.';
      case 'TENANT_MISMATCH':
        return 'You can only manage vendors in your own tenant.';
      default:
        return message;
    }
  }

  @override
  String toString() => 'AdminVendorException($code): $message';
}
