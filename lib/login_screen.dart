// تسجيل دخول فيسبوك جوه المتصفح الداخلي (الجلسة بتتحفظ للمرات الجاية)
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'theme.dart';
import 'web_bridge.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final bridge = WebBridge();

  @override
  void initState() {
    super.initState();
    bridge.ctl.loadRequest(Uri.parse('https://www.facebook.com/'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تسجيل دخول فيسبوك'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('تم', style: TextStyle(color: kOk, fontSize: 16)),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: kCard,
            padding: const EdgeInsets.all(10),
            child: const Text(
              'سجّل دخولك في فيسبوك هنا مرة واحدة، وبعدها اضغط "تم". الجلسة بتتحفظ جوه التطبيق.',
              style: TextStyle(color: kMute, fontSize: 12),
            ),
          ),
          Expanded(child: WebViewWidget(controller: bridge.ctl)),
        ],
      ),
    );
  }
}
