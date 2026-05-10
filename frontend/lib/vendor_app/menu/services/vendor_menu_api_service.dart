import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

/// Vendor-authenticated calls for EP-61–EP-67 and EP-102–EP-103.
class VendorMenuApiService {
  VendorMenuApiService(this._api);

  final ApiClient _api;

  static dynamic _unwrap(dynamic responseData) {
    if (responseData is Map &&
        responseData['success'] == true &&
        responseData.containsKey('data')) {
      return responseData['data'];
    }
    return responseData;
  }

  Exception _parse(DioException e) {
    final data = e.response?.data;
    var message = e.message ?? 'Request failed';
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map && err['message'] != null) {
        message = err['message'].toString();
      }
    }
    return Exception(message);
  }

  Future<List<Map<String, dynamic>>> getCategories() async {
    try {
      final res = await _api.get('/vendor/menu/categories');
      final inner = _unwrap(res.data);
      if (inner is List) {
        return inner.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return [];
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<List<Map<String, dynamic>>> getItems() async {
    try {
      final res = await _api.get('/vendor/menu/items');
      final inner = _unwrap(res.data);
      if (inner is List) {
        return inner.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return [];
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> createCategory(String name, {int displayOrder = 0}) async {
    try {
      await _api.post('/vendor/menu/categories', data: {
        'name': name,
        'display_order': displayOrder,
      });
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> updateCategory(String id, String name) async {
    try {
      await _api.dio.patch('/vendor/menu/categories/$id', data: {
        'name': name,
      });
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<String> uploadMenuImage(Uint8List bytes, String filename) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      });
      final res = await _api.dio.post('/vendor/menu/items/upload-image', data: formData);
      final inner = _unwrap(res.data);
      if (inner is Map && inner['url'] != null) return inner['url'].toString();
      throw Exception('Upload failed: no URL returned');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> createItem(Map<String, dynamic> data) async {
    try {
      await _api.post('/vendor/menu/items', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> updateItem(String id, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/vendor/menu/items/$id', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> toggleAvailability(String itemId, bool isAvailable) async {
    try {
      await _api.dio.patch(
        '/vendor/menu/items/$itemId/availability',
        data: {'is_available': isAvailable},
      );
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> deleteItem(String itemId) async {
    try {
      await _api.delete('/vendor/menu/items/$itemId');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<Map<String, dynamic>> getSlots() async {
    try {
      final res = await _api.get('/vendor/hours/slots');
      final inner = _unwrap(res.data);
      if (inner is Map) {
        return Map<String, dynamic>.from(inner);
      }
      return {'can_edit_slots': true, 'slots': <Map<String, dynamic>>[]};
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<Map<String, dynamic>> createSlot(Map<String, dynamic> data) async {
    try {
      final res = await _api.post('/vendor/hours/slots', data: data);
      final inner = _unwrap(res.data);
      return Map<String, dynamic>.from(inner as Map);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> updateSlot(String slotId, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/vendor/hours/slots/$slotId', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> deleteSlot(String slotId) async {
    try {
      await _api.delete('/vendor/hours/slots/$slotId');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<List<Map<String, dynamic>>> getHours() async {
    try {
      final res = await _api.get('/vendor/hours');
      final inner = _unwrap(res.data);
      if (inner is List) {
        return inner.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return [];
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> saveHours(List<Map<String, dynamic>> schedules) async {
    try {
      await _api.put('/vendor/hours', data: {'schedules': schedules});
    } on DioException catch (e) {
      throw _parse(e);
    }
  }
  Future<Map<String, dynamic>> getRatingSummary() async {
    try {
      final res = await _api.get('/vendor/discovery/ratings/summary');
      final inner = _unwrap(res.data);
      if (inner is Map) {
        return Map<String, dynamic>.from(inner);
      }
      return {};
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<List<Map<String, dynamic>>> getReviews({int page = 1}) async {
    try {
      final res = await _api.get('/vendor/discovery/ratings/reviews', queryParameters: {
        'page': page,
      });
      final inner = _unwrap(res.data);
      if (inner is List) {
        return inner.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      // sometimes list is wrapped in 'items' or similar for pagination
      if (inner is Map && inner.containsKey('items')) {
        final items = inner['items'];
        if (items is List) {
          return items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
      return [];
    } on DioException catch (e) {
      throw _parse(e);
    }
  }
  Future<List<Map<String, dynamic>>> getPromotions() async {
    try {
      // Note: The backend currently does not have a /vendor/discovery/promotions endpoint.
      // The existing /discovery/promotions is scoped to GUEST|USER role only.
      // When a vendor-specific promotions endpoint is added, update this URL.
      final res = await _api.get('/vendor/discovery/promotions');
      final inner = _unwrap(res.data);
      if (inner is List) {
        return inner.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return [];
    } on DioException catch (e) {
      // If the endpoint doesn't exist (404) or vendor role is not authorized (403),
      // return empty list instead of throwing — this is expected until the backend adds the endpoint.
      if (e.response?.statusCode == 404 || e.response?.statusCode == 403) {
        return [];
      }
      throw _parse(e);
    }
  }

  // ── Temporary closure ─────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getCapacitySettings() async {
    try {
      final res = await _api.get('/vendor/settings/order-limits');
      final inner = _unwrap(res.data);
      final data = inner is Map ? inner : {};
      return {
        'is_accepting_orders': data['is_accepting_orders'] as bool? ?? true,
        'pause_until': data['pause_until'] as String? ?? data['order_limits']?['pause_until'] as String?,
      };
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> updateCapacitySettings({bool? accepting, String? pauseUntil, bool clearPauseUntil = false}) async {
    try {
      final body = <String, dynamic>{};
      if (accepting != null) body['is_accepting_orders'] = accepting;
      if (clearPauseUntil) body['pause_until'] = null;
      else if (pauseUntil != null) body['pause_until'] = pauseUntil;
      await _api.patch('/vendor/settings/capacity', data: body);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── Holidays ──────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getHolidays() async {
    try {
      final res = await _api.get('/vendor/holidays');
      final inner = _unwrap(res.data);
      final list = inner is Map ? (inner['data'] as List? ?? []) : (inner is List ? inner : []);
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<Map<String, dynamic>> createHoliday(String isoDate, {String? reason}) async {
    try {
      final body = <String, dynamic>{'date': isoDate};
      if (reason != null && reason.isNotEmpty) body['reason'] = reason;
      final res = await _api.post('/vendor/holidays', data: body);
      final inner = _unwrap(res.data);
      return Map<String, dynamic>.from(inner as Map);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> deleteHoliday(String id) async {
    try {
      await _api.delete('/vendor/holidays/$id');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }
}
