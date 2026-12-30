// نماذج البيانات + تحليل الروابط (ترجمة parse_source / norm_url من بايثون)

class ParsedSource {
  final String kind; // page أو reel
  final String target;
  final String name;
  const ParsedSource(this.kind, this.target, this.name);
}

/// مفتاح مقارنة: من غير http/https ولا www ولا شرطة في الآخر ولا فرق حروف
String normUrl(String u) {
  var s = u.trim().toLowerCase();
  s = s.replaceFirst(RegExp(r'^https?://'), '');
  s = s.replaceFirst(RegExp(r'^(www\.|m\.)'), '');
  return s.replaceFirst(RegExp(r'/+$'), '');
}

ParsedSource parseSource(String input) {
  var raw = input.trim();
  if (!RegExp(r'^https?://').hasMatch(raw)) raw = 'https://$raw';
  final u = Uri.tryParse(raw);
  if (u == null) throw const FormatException('الرابط غير صالح');
  final host = u.host.toLowerCase();
  if (!(host.endsWith('facebook.com') || host.endsWith('fb.watch'))) {
    throw const FormatException('الرابط مش من فيسبوك');
  }
  final path = u.path.toLowerCase();
  if (host.endsWith('fb.watch') ||
      RegExp(r'/(reel|videos|watch|share/(r|v))\b').hasMatch(path) ||
      u.query.contains('v=')) {
    return ParsedSource('reel', raw, 'ريل');
  }
  final first = u.path.split('/').where((p) => p.isNotEmpty).toList();
  if (first.isEmpty && u.query.isEmpty) {
    throw const FormatException('الرابط ناقص اسم الصفحة');
  }
  if (first.isEmpty) throw const FormatException('الرابط ناقص اسم الصفحة');
  if (first[0] == 'profile.php') {
    final pid = u.queryParameters['id'] ?? '';
    return ParsedSource(
        'page', 'https://www.facebook.com/profile.php?id=$pid&sk=reels_tab', pid);
  }
  return ParsedSource('page', 'https://www.facebook.com/${first[0]}/reels/', first[0]);
}

class ReelItem {
  final String link;
  final int order;
  String? video;
  int? ts;
  String? err;
  ReelItem({required this.link, required this.order});
}

class SourceData {
  final String name;
  final List<ReelItem> items;
  SourceData(this.name, this.items);
}

class QueueEntry {
  final String name;
  final ReelItem item;
  QueueEntry(this.name, this.item);
}

String _two(int n) => n.toString().padLeft(2, '0');

String fmtDate(int? ts) {
  if (ts == null) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
  return '${d.year}-${_two(d.month)}-${_two(d.day)}';
}

String shortErr(Object e) {
  var s = e.toString();
  for (final p in ['Exception: ', 'FormatException: ']) {
    if (s.startsWith(p)) s = s.substring(p.length);
  }
  return s.length > 90 ? s.substring(0, 90) : s;
}
