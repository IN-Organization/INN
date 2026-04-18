import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:app/app_colors.dart';
import 'package:app/user/paymob_return_parent_channel.dart';

/// Full-screen Paymob iframe checkout. Pops `true` when navigation suggests success.
class PaymobHostCheckoutScreen extends StatefulWidget {
  final String iframeUrl;

  const PaymobHostCheckoutScreen({super.key, required this.iframeUrl});

  @override
  State<PaymobHostCheckoutScreen> createState() => _PaymobHostCheckoutScreenState();
}

class _PaymobHostCheckoutScreenState extends State<PaymobHostCheckoutScreen> {
  late final WebViewController _controller;
  var _loading = true;
  Object? _paymobReturnListenHandle;

  bool _looksSuccessful(String url) {
    final u = url.toLowerCase();
    if (u.contains('success=false') || u.contains('failed=true')) {
      return false;
    }
    if (u.contains('success=true')) return true;
    if (u.contains('accept.paymob.com') &&
        (u.contains('/success') || u.contains('success'))) {
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    final c = WebViewController();
    // webview_flutter_web is iframe-based: no setJavaScriptMode / NavigationDelegate.
    if (!kIsWeb) {
      c.setJavaScriptMode(JavaScriptMode.unrestricted);
      c.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (String url) {
            if (mounted) setState(() => _loading = false);
            if (_looksSuccessful(url) && mounted) {
              Navigator.of(context).pop(true);
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            if (_looksSuccessful(request.url) && mounted) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) Navigator.of(context).pop(true);
              });
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    } else {
      _loading = false;
      _paymobReturnListenHandle = paymobReturnListenStart(() {
        if (!mounted) return;
        Navigator.of(context).pop(true);
      });
    }
    c.loadRequest(Uri.parse(widget.iframeUrl));
    _controller = c;
  }

  @override
  void dispose() {
    paymobReturnListenEnd(_paymobReturnListenHandle);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pay securely'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        actions: [
          if (kIsWeb)
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Continue'),
            ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading)
            const Center(
              child: CircularProgressIndicator(color: innGreen),
            ),
        ],
      ),
    );
  }
}
