// حالة التطبيق: المصادر + عدد الريلز + اللي اتجلب + الترتيب بالتناوب
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class ReelController extends ChangeNotifier {
  ReelController(this._prefs) {
    sources = dedupe(_prefs.getStringList('sources') ?? const []);
    count = (_prefs.getInt('count') ?? 3).clamp(1, 30).toInt();
  }

  final SharedPreferences _prefs;
  late List<String> sources;
  late int count;
  final Map<String, SourceData> data = {};
  final Map<String, String> status = {};

  static List<String> dedupe(Iterable<String> urls) {
    final seen = <String>{};
    final out = <String>[];
    for (final u in urls) {
      final k = normUrl(u);
      if (k.isNotEmpty && seen.add(k)) out.add(u.trim());
    }
    return out;
  }

  void _save() {
    _prefs.setStringList('sources', sources);
    _prefs.setInt('count', count);
  }

  /// يضيف اللينكات (سطر لكل لينك) في الأول أو في الآخر، ويرجّع رسالة للمستخدم
  String addMany(String text, {required bool atStart}) {
    final good = <String>[];
    var bad = 0;
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      try {
        parseSource(line);
        good.add(line);
      } on FormatException {
        bad++;
      }
    }
    final nw = dedupe(good);
    final have = sources.map(normUrl).toSet();
    final fresh = nw.where((u) => !have.contains(normUrl(u))).toList();
    final skipped = nw.length - fresh.length;
    sources = atStart ? [...fresh, ...sources] : [...sources, ...fresh];
    _save();
    notifyListeners();
    var msg = fresh.isNotEmpty
        ? 'اتضاف ${fresh.length} ${atStart ? 'في الأول' : 'في الآخر'}'
        : 'مفيش لينك جديد';
    if (skipped > 0) msg += ' — $skipped موجود قبل كده';
    if (bad > 0) msg += ' — $bad رابط غير صالح';
    return msg;
  }

  void removeAt(int i) {
    final u = sources[i];
    data.remove(u);
    status.remove(u);
    sources = [...sources]..removeAt(i);
    _save();
    notifyListeners();
  }

  void setCount(int n) {
    count = n.clamp(1, 30).toInt();
    _save();
    notifyListeners();
  }

  void setStatus(String u, String s) {
    status[u] = s;
    notifyListeners();
  }

  void setData(String u, SourceData d) {
    data[u] = d;
    notifyListeners();
  }

  /// alt = ريل من كل صفحة بالتناوب ، grouped = كل ريلز صفحة ورا بعض
  List<QueueEntry> ordered(String mode) {
    final out = <QueueEntry>[];
    if (mode == 'grouped') {
      for (final u in sources) {
        final d = data[u];
        if (d != null) out.addAll(d.items.map((it) => QueueEntry(d.name, it)));
      }
      return out;
    }
    var n = 0;
    for (final u in sources) {
      final d = data[u];
      if (d != null && d.items.length > n) n = d.items.length;
    }
    for (var r = 0; r < n; r++) {
      for (final u in sources) {
        final d = data[u];
        if (d != null && r < d.items.length) {
          out.add(QueueEntry(d.name, d.items[r]));
        }
      }
    }
    return out;
  }

  List<QueueEntry> ready(String mode) =>
      ordered(mode).where((e) => e.item.video != null).toList();
}
