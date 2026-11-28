import 'dart:math' as math;

/// Removes HTML tags and decodes common HTML entities.
String decodeHtml(String input) {
  var out = input.replaceAll(RegExp(r'</p>|<br\s*/?>|</li>', caseSensitive: false), '\n');
  out = out.replaceAll(RegExp(r'<[^>]*>'), '');
  out = out.replaceAllMapped(RegExp(r'&#[xX]([0-9a-fA-F]+);'), (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)));
  out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m.group(1)!)));
  const named = <String, String>{
    '&amp;': '&',
    '&quot;': '"',
    '&apos;': "'",
    '&lt;': '<',
    '&gt;': '>',
    '&nbsp;': ' ',
    '&hellip;': '\u2026',
    '&ndash;': '\u2013',
    '&mdash;': '\u2014',
    '&rsquo;': '\u2019',
    '&lsquo;': '\u2018',
    '&ldquo;': '\u201C',
    '&rdquo;': '\u201D',
  };
  named.forEach((k, v) {
    out = out.replaceAll(k, v);
  });
  out = out.replaceAll(RegExp(r'[ \t]+'), ' ').replaceAll(RegExp(r'\s*\n\s*'), '\n');
  return out.trim();
}

double minorToDouble(dynamic value, int unit) {
  final n = double.tryParse('${value ?? ''}') ?? 0;
  return n / math.pow(10, unit);
}

/// 5499 -> "5,499", 549.5 -> "549.50"
String formatAmount(double v) {
  final isWhole = v == v.roundToDouble();
  final s = v.abs().toStringAsFixed(isWhole ? 0 : 2);
  final parts = s.split('.');
  final intPart = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  final res = buf.toString() + (parts.length > 1 ? '.${parts[1]}' : '');
  return v < 0 ? '-$res' : res;
}

String money(double v, String symbol) => '$symbol${formatAmount(v)}';
