import 'package:flutter/material.dart';

bool discoveryImageIsNetwork(String? url) =>
    url != null && (url.startsWith('http://') || url.startsWith('https://'));

/// Renders a promotion/vendor image from either a network URL or a local asset path.
Widget discoveryRemoteOrAssetImage(
  String? url, {
  required BoxFit fit,
  Widget? placeholder,
  Widget Function(BuildContext, Object, StackTrace?)? error,
}) {
  final ph = placeholder ?? const ColoredBox(color: Color(0xFFE8E8E8));
  if (url == null || url.isEmpty) return ph;
  if (discoveryImageIsNetwork(url)) {
    return Image.network(
      url,
      fit: fit,
      errorBuilder: error ??
          (_, __, ___) =>
              const Icon(Icons.storefront_outlined, color: Colors.grey),
    );
  }
  return Image.asset(
    url,
    fit: fit,
    errorBuilder: error,
  );
}
