/// Parses ISO-8601 timestamps from the API and returns a [DateTime] in the
/// **device's local** timezone for UI formatting.
///
/// Nest/Prisma often emit UTC instants **without** a `Z` suffix (e.g.
/// `2026-05-09T18:18:00.000`). Dart's [DateTime.parse] treats those as **local**
/// wall time, which shifts India (+5:30) orders by ~5.5h. When there is no
/// explicit zone, we interpret the value as UTC then convert to local.
bool _hasExplicitTimezone(String s) {
  if (s.endsWith('Z') || s.endsWith('z')) return true;
  return RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(s) ||
      RegExp(r'[+-]\d{4}$').hasMatch(s);
}

/// True if this looks like a full date+time (not a calendar date only).
bool _looksLikeInstant(String s) {
  final t = s.replaceFirst(' ', 'T');
  return t.contains('T') && RegExp(r'T\d{2}:\d{2}').hasMatch(t);
}

DateTime _parseToLocal(String s) {
  if (!_hasExplicitTimezone(s) && _looksLikeInstant(s)) {
    final normalized = s.replaceFirst(' ', 'T').trim();
    final withUtc = normalized.endsWith('Z') || normalized.endsWith('z')
        ? normalized
        : '${normalized}Z';
    return DateTime.parse(withUtc).toLocal();
  }
  final dt = DateTime.parse(s);
  return dt.isUtc ? dt.toLocal() : dt;
}

DateTime parseApiDateTimeToLocal(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return DateTime.now();
  return _parseToLocal(s);
}

DateTime? tryParseApiDateTimeToLocal(String? raw) {
  if (raw == null) return null;
  final s = raw.trim();
  if (s.isEmpty) return null;
  try {
    return _parseToLocal(s);
  } catch (_) {
    return null;
  }
}




