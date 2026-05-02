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
}
