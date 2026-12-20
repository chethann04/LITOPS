bool get isNativeRustLoaded => false;

bool nativeIsValidUsn(String input) => _dartIsValidUsn(input);
String nativeExtractUsn(String raw) => _dartExtractUsn(raw);
int nativeFuzzyScore(String query, String candidate) =>
    _dartFuzzyScore(query, candidate);

final _usnRegex = RegExp(r'^\d[A-Z]{2}\d{2}[A-Z]{2,3}\d{2,3}$');
final _usnTokenRegex = RegExp(r'[A-Z0-9]+');

bool _dartIsValidUsn(String input) =>
    _usnRegex.hasMatch(input.trim().toUpperCase());

String _dartExtractUsn(String raw) {
  var cleaned = raw.replaceAll('\x00', '').trim();
  if (cleaned.length >= 3 && cleaned.substring(0, 3).toUpperCase() == ']C1') {
    cleaned = cleaned.substring(3).trim();
  }
  cleaned = cleaned.replaceAll(RegExp(r'^\*+|\*+$'), '').trim();
  final upper = cleaned.toUpperCase();
  if (_usnRegex.hasMatch(upper)) return upper;
  for (final match in _usnTokenRegex.allMatches(upper)) {
    final token = match.group(0)!;
    if (_usnRegex.hasMatch(token)) return token;
  }
  return upper;
}

int _dartFuzzyScore(String query, String candidate) {
  final q = query.trim().toLowerCase();
  final c = candidate.trim().toLowerCase();
  if (q.isEmpty) return 1;
  if (c.isEmpty) return 0;
  if (c == q) return 1000;
  if (c.startsWith(q)) return 800 - (c.length - q.length).clamp(0, 200);
  final pos = c.indexOf(q);
  if (pos >= 0) return 500 - pos.clamp(0, 200);
  return 0;
}
