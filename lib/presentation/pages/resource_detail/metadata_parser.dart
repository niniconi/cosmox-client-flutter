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
