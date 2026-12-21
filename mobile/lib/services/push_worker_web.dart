import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<web.ServiceWorker> _activeWorker(Uri script) async {
  final registration = await web.window.navigator.serviceWorker
      .register(script.toString().toJS)
      .toDart;
  // This scope does not control the app document, so navigator.ready is
  // not appropriate here. Wait for this specific registration.
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (DateTime.now().isBefore(deadline)) {
    final worker = registration.active;
    if (worker != null && worker.state == 'activated') return worker;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException('Service worker activation');
}

Future<void> preparePushWorker(Uri script) async {
  await _activeWorker(script);
}

Future<void> startWorkerTimer(Uri script, String uid) async {
  final worker = await _activeWorker(script);
  final channel = web.MessageChannel();
  final result = Completer<String>();
  channel.port1.onmessage = ((web.MessageEvent event) {
    if (!result.isCompleted) result.complete((event.data as JSString).toDart);
  }).toJS;
  try {
    worker.postMessage(
      {'type': 'start-push-diagnostics', 'uid': uid}.jsify(),
      [channel.port2].toJS,
    );
    final status = await result.future.timeout(const Duration(seconds: 15));
    if (status != 'ok') throw StateError(status);
  } finally {
    channel.port1.close();
    channel.port2.close();
  }
}
