import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/order_model.dart';
import '../services/order_service.dart';

final orderDetailProvider =
    FutureProvider.family<OrderDetail, String>((ref, orderId) async {
  return ref.read(orderServiceProvider).getOrder(orderId);
});

