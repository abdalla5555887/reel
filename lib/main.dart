// ReelFlow - عارض الريلز بالتناوب (أندرويد)
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'controller.dart';
import 'fetch_screen.dart';
import 'login_screen.dart';
import 'models.dart';
import 'player_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(ReelApp(c: ReelController(prefs)));
}

class ReelApp extends StatelessWidget {
  final ReelController c;
  const ReelApp({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ReelFlow',
      theme: buildTheme(),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: HomePage(c: c),
    );
  }
}

class HomePage extends StatefulWidget {
  final ReelController c;
  const HomePage({super.key, required this.c});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final box = TextEditingController();
  ReelController get c => widget.c;

  @override
  void dispose() {
    box.dispose();
    super.dispose();
  }

  void _snack(String s) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s)));
  }

  void _add(bool atStart) {
    final msg = c.addMany(box.text, atStart: atStart);
    box.clear();
    FocusScope.of(context).unfocus();
    _snack(msg);
  }

  Future<void> _fetch() async {
    if (c.sources.isEmpty) {
      _snack('ضيف لينكات صفحات الأول');
      return;
    }
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => FetchScreen(c: c)));
    if (mounted) _snack('خلص الجلب — اضغط تشغيل');
  }

  void _play(String mode) {
    final r = c.ready(mode);
    if (r.isEmpty) {
      _snack('اضغط جلب آخر الريلز الأول (ولازم يطلع ريل جاهز)');
      return;
    }
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => PlayerScreen(entries: r)));
  }

  String _short(String u) => u
      .replaceFirst('https://www.facebook.com/', '')
      .replaceFirst('https://', '');

  Color _statusColor(String s) {
    if (s.startsWith('فشل')) return kBad;
    if (s.contains('…') || s.contains('بلا') || s.contains('اتوقف')) return kWarn;
    if (s.contains('ريل')) return kOk;
    return kMute;
  }

  Widget _card({required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: cardDeco(),
        child: child,
      );

  Widget _title(String t, {String? badge}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          if (badge != null) ...[
            const SizedBox(width: 8),
            Text(badge, style: const TextStyle(color: kAccent)),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.circle, size: 10, color: kAccent),
          SizedBox(width: 8),
          Text('ReelFlow', style: TextStyle(fontWeight: FontWeight.bold)),
        ]),
        actions: [
          IconButton(
            tooltip: 'تسجيل دخول فيسبوك',
            icon: const Icon(Icons.login),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LoginScreen())),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (_, __) {
          final queue = c.ordered('alt');
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (c.sources.isEmpty)
                _card(
                  child: const Text(
                    '1) اضغط أيقونة تسجيل الدخول فوق وسجّل دخولك في فيسبوك مرة واحدة.\n'
                    '2) ألصق لينكات الصفحات (لينك في كل سطر) واضغط إضافة.\n'
                    '3) اضغط "جلب آخر الريلز" واستنى.\n'
                    '4) اضغط تشغيل.',
                    style: TextStyle(color: kMute, height: 1.6),
                  ),
                ),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _title('إضافة صفحات'),
                    TextField(
                      controller: box,
                      minLines: 3,
                      maxLines: 6,
                      keyboardType: TextInputType.multiline,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        hintText: 'https://www.facebook.com/اسم-الصفحة\n(لينك في كل سطر)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                          child: FilledButton(
                              onPressed: () => _add(false),
                              child: const Text('إضافة في الآخر'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: OutlinedButton(
                              onPressed: () => _add(true),
                              child: const Text('إضافة في الأول'))),
                    ]),
                  ],
                ),
              ),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _title('المصادر', badge: '${c.sources.length}'),
                    if (c.sources.isEmpty)
                      const Text('لسه مفيش صفحات.',
                          style: TextStyle(color: kMute)),
                    for (var i = 0; i < c.sources.length; i++)
                      Builder(builder: (_) {
                        final u = c.sources[i];
                        final st = c.status[u] ??
                            (c.data.containsKey(u)
                                ? '${c.data[u]!.items.length} ريل'
                                : '—');
                        return Row(children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_short(u),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: TextDirection.ltr),
                                  Text(st,
                                      style: TextStyle(
                                          color: _statusColor(st), fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: kBad),
                            onPressed: () => c.removeAt(i),
                          ),
                        ]);
                      }),
                    const Divider(color: kLine, height: 24),
                    Row(children: [
                      const Expanded(child: Text('عدد الريلز من كل صفحة')),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => c.setCount(c.count - 1),
                      ),
                      Text('${c.count}',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => c.setCount(c.count + 1),
                      ),
                    ]),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: _fetch,
                icon: const Icon(Icons.cloud_download),
                label: const Text('جلب آخر الريلز', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _play('alt'),
                    icon: const Icon(Icons.shuffle),
                    label: const Text('تشغيل بالتناوب'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _play('grouped'),
                    icon: const Icon(Icons.view_list),
                    label: const Text('صفحة بصفحة'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _title('قايمة التشغيل', badge: '${queue.length}'),
                    if (queue.isEmpty)
                      const Text('اضغط "جلب آخر الريلز" الأول.',
                          style: TextStyle(color: kMute)),
                    for (var i = 0; i < queue.length; i++)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Text('${i + 1}',
                            style: const TextStyle(color: kMute)),
                        title: Text(queue[i].name),
                        subtitle: Text(fmtDate(queue[i].item.ts),
                            style: const TextStyle(color: kMute)),
                        trailing: Icon(
                          queue[i].item.video != null
                              ? Icons.check_circle
                              : Icons.error_outline,
                          color: queue[i].item.video != null ? kOk : kBad,
                          size: 20,
                        ),
                        onTap: () => launchUrl(Uri.parse(queue[i].item.link),
                            mode: LaunchMode.externalApplication),
                      ),
                    if (queue.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                            'اضغط على أي ريل لفتحه في فيسبوك. علامة ✗ يعني مفيش رابط فيديو اتقرأ منه.',
                            style: TextStyle(color: kMute, fontSize: 11)),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
