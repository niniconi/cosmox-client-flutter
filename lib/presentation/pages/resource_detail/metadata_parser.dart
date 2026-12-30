import 'package:cosmox_client_flutter/core/sdk_proxy.dart';

/// Keeps the readable part of a raw file name (strips bracketed tags).
String cleanFileName(String raw) {
  var s = raw.trim();
  while (s.startsWith('[')) {
    final end = s.indexOf(']');
    if (end < 0) break;
    s = s.substring(end + 1).trimLeft();
  }
  if (s.isEmpty) return raw;
  return s;
}

/// Resolves the auth-aware pull URL for a cover file map id, or null when
/// absent or the pull fails. Empty results are treated as null so callers can
/// show a fallback.
Future<String?> coverUrl(BigInt? coverFileMapId) async {
  if (coverFileMapId == null) return null;
  try {
    final url = await SdkProxy.instance.itemPull(id: coverFileMapId);
    return url.isEmpty ? null : url;
  } catch (_) {
    return null;
  }
}
