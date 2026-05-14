import 'package:flutter_riverpod/flutter_riverpod.dart';

class PendingDocUpload {
  final String docType;
  final List<int> bytes;
  final String fileName;

  const PendingDocUpload({
    required this.docType,
    required this.bytes,
    required this.fileName,
  });
}

class VendorPendingUploadsNotifier extends StateNotifier<List<PendingDocUpload>> {
  VendorPendingUploadsNotifier() : super([]);

  void setUpload(String docType, List<int> bytes, String fileName) {
    final updated = state.where((d) => d.docType != docType).toList();
    updated.add(PendingDocUpload(docType: docType, bytes: bytes, fileName: fileName));
    state = List.unmodifiable(updated);
  }

  void removeUpload(String docType) {
    state = List.unmodifiable(state.where((d) => d.docType != docType).toList());
  }

  void clear() {
    state = [];
  }
}

final vendorPendingUploadsProvider =
    StateNotifierProvider<VendorPendingUploadsNotifier, List<PendingDocUpload>>(
  (ref) => VendorPendingUploadsNotifier(),
);

