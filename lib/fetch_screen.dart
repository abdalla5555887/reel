// جلب آخر الريلز: بنفتح كل صفحة في المتصفح الداخلي (المسجّل دخول) ونقرأ لينكات الريلز
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'controller.dart';
import 'models.dart';
import 'theme.dart';
import 'web_bridge.dart';

class FetchScreen extends StatefulWidget {
  final ReelController c;
  const FetchScreen({super.key, required this.c});

  @override
  State<FetchScreen> createState() => _FetchScreenState();
}

class _FetchScreenState extends State<FetchScreen> {
  final bridge = WebBridge();
  bool stop = false;
  bool stopping = false;
  ReelController get c => widget.c;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    stop = true;
    super.dispose();
  }

  Future<void> _sleep(int ms) => Future.delayed(Duration(milliseconds: ms));

  Future<List<String>> _hrefs() async {
    final r = await bridge.evalAsync(hrefsJs);
    if (r is List) return r.map((e) => e.toString()).toList();
    return [];
  }

  Future<List<String>> _pageReelLinks(String url, int limit) async {
    await bridge.goto(url);
    var ok = false;
    for (var i = 0; i < 25 && !stop; i++) {
      try {
        if ((await _hrefs()).isNotEmpty) {
          ok = true;
          break;
        }
      } catch (_) {}
      await _sleep(1000);
    }
    if (!ok) {
      if (stop) return [];
      String title = '';
      try {
        title = (await bridge.evalAsync('return document.title;')).toString();
      } catch (_) {}
      if (RegExp(r'log in|log into|تسجيل الدخول', caseSensitive: false)
          .hasMatch(title)) {
        throw 'الجلسة مش مسجّلة — اضغط أيقونة تسجيل الدخول';
      }
      return [];
    }
    final seen = <String>{};
    final links = <String>[];
    var stale = 0;
    // فيسبوك بيحمّل الريلز على دفعات: ننزل لتحت لحد ما يكفي العدد
    for (var it = 0; it < 40 && !stop; it++) {
      final before = links.length;
      for (final h in await _hrefs()) {
        final m = RegExp(r'/reel/(\d+)').firstMatch(h);
        if (m != null && seen.add(m.group(1)!)) {
          links.add('https://www.facebook.com/reel/${m.group(1)}');
        }
      }
      if (links.length >= limit) break;
      stale = links.length == before ? stale + 1 : 0;
      if (stale >= 8) break; // الصفحة خلصت أو فيسبوك وقّف التحميل
      try {
        await bridge.evalAsync(scrollJs);
      } catch (_) {}
      await _sleep(1800);
    }
    return links.length > limit ? links.sublist(0, limit) : links;
  }

  ({String? video, int? ts}) _parseEx(dynamic r) {
    if (r is Map) {
      final v = r['video'];
      final t = r['ts'];
      return (
        video: (v is String && v.isNotEmpty) ? v : null,
        ts: t is num ? t.toInt() : null
      );
    }
    return (video: null, ts: null);
  }

  /// رابط الفيديو المباشر + وقت النشر من كود صفحة الريل (بجلسة الدخول)
  Future<({String? video, int? ts})> _extract(String link,
      {required bool viaPage}) async {
    if (!viaPage) {
      try {
        final r = await bridge.evalAsync(
            '$exJs const url=${jsonEncode(link)};'
            'const resp=await fetch(url,{credentials:"include"});'
            'const t=await resp.text(); return ex(t);');
        final p = _parseEx(r);
        if (p.video != null) return p;
      } catch (_) {}
    }
    // احتياطي: نفتح صفحة الريل نفسها ونقرأ كودها
    await bridge.goto(link);
    await _sleep(3000);
    final r = await bridge
        .evalAsync('$exJs return ex(document.documentElement.outerHTML);');
    return _parseEx(r);
  }

  Future<void> _run() async {
    final n = c.count;
    for (final u in List<String>.from(c.sources)) {
      if (stop) break;
      try {
        c.setStatus(u, 'جارٍ التحميل…');
        final p = parseSource(u);
        var note = '';
        List<String> links;
        if (p.kind == 'reel') {
          links = [p.target];
        } else {
          final pool = math.min(80, math.max(n * 4, 40));
          final found = await _pageReelLinks(p.target, pool);
          // رقم الريل بيزيد مع الوقت: نرتّب بالأحدث ونختار أول N
          found.sort((a, b) => (int.tryParse(b.split('/').last) ?? 0)
              .compareTo(int.tryParse(a.split('/').last) ?? 0));
          links = found.take(n).toList();
          if (found.length < n) note = ' — الصفحة رجّعت ${found.length} بس من $n';
        }
        final items = <ReelItem>[];
        for (var i = 0; i < links.length; i++) {
          if (stop) break;
          c.setStatus(u, 'فيديو ${i + 1}/${links.length}…');
          final it = ReelItem(link: links[i], order: i);
          try {
            final r = await _extract(links[i], viaPage: p.kind == 'reel');
            it.video = r.video;
            it.ts = r.ts;
            if (it.video == null) it.err = 'مفيش رابط فيديو في الصفحة';
          } catch (e) {
            it.err = shortErr(e);
          }
          items.add(it);
        }
        final okCount = items.where((x) => x.video != null).length;
        if (stop) {
          if (items.isNotEmpty) {
            c.setData(u, SourceData(p.name, items));
            c.setStatus(u, 'اتوقف — $okCount ريل جاهز');
          } else {
            c.setStatus(u, 'اتوقف');
          }
          break;
        }
        // ترتيب نهائي بالتاريخ الفعلي: الأحدث الأول (والترتيب الأصلي عند التساوي)
        items.sort((a, b) {
          final d = (b.ts ?? 0).compareTo(a.ts ?? 0);
          return d != 0 ? d : a.order.compareTo(b.order);
        });
        c.setData(u, SourceData(p.name, items));
        c.setStatus(
            u,
            items.isEmpty
                ? 'بلا ريلز'
                : '$okCount ريل جاهز'
                    '${okCount < items.length ? ' (${items.length - okCount} فشل)' : ''}'
                    '$note');
      } catch (e) {
        c.setStatus(u, 'فشل: ${shortErr(e)}');
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('جلب الريلز'),
        actions: [
          TextButton(
            onPressed: stopping
                ? null
                : () => setState(() {
                      stop = true;
                      stopping = true;
                    }),
            child: Text(stopping ? 'جارٍ الإيقاف…' : 'إيقاف',
                style: const TextStyle(color: kBad)),
          ),
        ],
      ),
      body: Column(
        children: [
          const LinearProgressIndicator(minHeight: 3),
          SizedBox(height: 280, child: WebViewWidget(controller: bridge.ctl)),
          Expanded(
            child: ListenableBuilder(
              listenable: c,
              builder: (_, __) => ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final u in c.sources)
                    ListTile(
                      dense: true,
                      title: Text(
                        u
                            .replaceFirst('https://www.facebook.com/', '')
                            .replaceFirst('https://', ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(c.status[u] ?? 'في الانتظار',
                          style: const TextStyle(color: kMute)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
