// Web-only postMessage bridge; conditional import keeps this off mobile builds.
// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:async';
import 'dart:html' as html;

import 'package:app/config/api_config.dart';
import 'package:flutter/foundation.dart';

bool _isContinuePayload(Object? data) {
  if (data == null) return false;
  if (data is Map) {
    return data['source'] == 'in-paymob-return' && data['action'] == 'continue';
  }
  // postMessage attaches a JS object; on the web compiler this is readable via dynamic.
  try {
    final dynamic d = data;
    return d.source == 'in-paymob-return' && d.action == 'continue';
  } catch (_) {
    return false;
  }
}

/// Listens for [postMessage] from `/paymob/return` inside the checkout iframe.
Object? paymobReturnListenStart(void Function() onContinue) {
  final allowed = paymobPostMessageAllowedOrigins();
  if (allowed.isEmpty) return null;

  final sub = html.window.onMessage.listen((html.Event e) {
    final ev = e as html.MessageEvent;
    if (!allowed.contains(ev.origin)) {
      if (kDebugMode && _isContinuePayload(ev.data)) {
        debugPrint(
          'Paymob postMessage: ignored (origin mismatch). event.origin=${ev.origin} '
          'allowed=$allowed. Set INN_PAYMOB_POST_MESSAGE_ORIGINS in .env to your public '
          'return-page origin (e.g. ngrok) if it differs from INN_API_URL.',
        );
      }
      return;
    }
    if (!_isContinuePayload(ev.data)) return;
    onContinue();
  });
  return sub;
}

void paymobReturnListenEnd(Object? handle) {
  if (handle is StreamSubscription) {
    handle.cancel();
  }
}
