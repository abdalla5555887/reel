// المتصفح الداخلي (WebView) + تشغيل جافاسكربت وانتظار النتيجة
import 'dart:async';
import 'dart:convert';

import 'package:webview_flutter/webview_flutter.dart';

/// متصفح سطح مكتب عشان فيسبوك ما يعرضش صفحة "افتح التطبيق" بتاعة الموبايل
const desktopUa =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

class WebBridge {
  WebBridge() {
    ctl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(desktopUa)
      ..addJavaScriptChannel('RF', onMessageReceived: _onMsg)
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) {
        final c = _page;
        if (c != null && !c.isCompleted) c.complete();
      }));
  }

  late final WebViewController ctl;
  final Map<int, Completer<dynamic>> _pending = {};
  int _id = 0;
  Completer<void>? _page;

  void _onMsg(JavaScriptMessage m) {
    try {
      final j = jsonDecode(m.message) as Map<String, dynamic>;
      final c = _pending.remove(j['id'] as int);
      if (c == null || c.isCompleted) return;
      if (j['ok'] == true) {
        c.complete(j['v']);
      } else {
        c.completeError(j['e'] ?? 'JS error');
      }
    } catch (_) {}
  }

  /// يفتح رابط ويستنى لحد ما الصفحة تخلص تحميل (أقصى 45 ثانية)
  Future<void> goto(String url) async {
    _page = Completer<void>();
    await ctl.loadRequest(Uri.parse(url));
    await _page!.future.timeout(const Duration(seconds: 45), onTimeout: () {});
  }

  /// يشغّل كود جافاسكربت (جسم دالة async بترجّع قيمة JSON) ويرجّع النتيجة
  Future<dynamic> evalAsync(String body,
      {Duration timeout = const Duration(seconds: 40)}) {
    final id = ++_id;
    final c = Completer<dynamic>();
    _pending[id] = c;
    ctl.runJavaScript(
        '(async()=>{try{const __r=await (async()=>{$body})();'
        'RF.postMessage(JSON.stringify({id:$id,ok:true,v:__r===undefined?null:__r}));}'
        'catch(e){RF.postMessage(JSON.stringify({id:$id,ok:false,e:String(e)}));}})()');
    return c.future.timeout(timeout, onTimeout: () {
      _pending.remove(id);
      throw TimeoutException('انتهت مهلة الصفحة');
    });
  }
}

/// دالة ex(t): بتدوّر جوه كود صفحة الريل على رابط الفيديو ووقت النشر
const exJs = r'''
function ex(t){
  const pats=[/"browser_native_hd_url"\s*:\s*"([^"]+)"/,/"playable_url_quality_hd"\s*:\s*"([^"]+)"/,/"browser_native_sd_url"\s*:\s*"([^"]+)"/,/"playable_url"\s*:\s*"([^"]+)"/];
  let v=null;
  for(const p of pats){
    const m=t.match(p);
    if(m){
      try{v=JSON.parse('"'+m[1]+'"');}catch(e){v=m[1].replace(/\\\//g,'/');}
      break;
    }
  }
  const tm=t.match(/"(?:creation_time|publish_time|created_time)"\s*:\s*(\d{9,11})/);
  return {video:v,ts:tm?parseInt(tm[1],10):null,len:t.length};
}
''';

const hrefsJs = r'''
return [...document.querySelectorAll('a[href*="/reel/"]')].map(a=>a.href);
''';

/// نزول لتحت عشان فيسبوك يحمّل الدفعة الجاية من الريلز
const scrollJs = r'''
const as=[...document.querySelectorAll('a[href*="/reel/"]')];
const last=as[as.length-1];
if(last){
  last.scrollIntoView({block:'end'});
  let el=last.parentElement;
  while(el){
    const oy=getComputedStyle(el).overflowY;
    if((oy==='auto'||oy==='scroll')&&el.scrollHeight>el.clientHeight+50){el.scrollTop=el.scrollHeight;break;}
    el=el.parentElement;
  }
}
window.scrollBy(0,1500);
window.scrollTo(0,document.body.scrollHeight);
return true;
''';
