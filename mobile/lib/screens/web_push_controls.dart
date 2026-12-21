import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/students_controller.dart';
import '../services/push_worker_stub.dart'
    if (dart.library.js_interop) '../services/push_worker_web.dart';

class WebPushControls extends StatefulWidget {
  const WebPushControls({super.key, this.uid});

  final String? uid;

  @override
  State<WebPushControls> createState() => _WebPushControlsState();
}

class _WebPushControlsState extends State<WebPushControls>
    with AutomaticKeepAliveClientMixin<WebPushControls> {
  @override
  bool get wantKeepAlive => true;

  static const _vapidKey = String.fromEnvironment('FIREBASE_WEB_VAPID_KEY');
  static final _worker = Uri.base
      .resolve('push/firebase-messaging-sw.js')
      .replace(
        queryParameters: {
          'apiKey': webFirebaseOptions.apiKey,
          'appId': webFirebaseOptions.appId,
          'messagingSenderId': webFirebaseOptions.messagingSenderId,
          'projectId': webFirebaseOptions.projectId,
          'authDomain': webFirebaseOptions.authDomain,
          'databaseURL': databaseUrl,
        },
      );

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  StreamSubscription<RemoteMessage>? _foreground;
  bool _supported = false;
  bool _busy = false;
  String? _status;
  String? _token;
  String? _lastMessage;

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    try {
      final supported = await _messaging.isSupported();
      if (!mounted) return;
      if (!supported) {
        setState(
          () => _status =
              'Веб-пуши недоступны. Откройте приложение через HTTPS или localhost в браузере с поддержкой Web Push.',
        );
        return;
      }
      _foreground = FirebaseMessaging.onMessage.listen((event) {
        if (!mounted) return;
        final notification = event.notification;
        final parts = [
          notification?.title,
          notification?.body,
        ].whereType<String>().where((part) => part.isNotEmpty);
        setState(
          () => _lastMessage = parts.isEmpty
              ? 'Получено сообщение FCM.'
              : parts.join(' · '),
        );
      });
      setState(() => _supported = true);
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Не удалось загрузить Firebase Messaging.');
      }
    }
  }

  Future<void> _enable() async {
    setState(() => _token = null);
    // Start the permission request directly from the click handler.
    final settings = await _messaging.requestPermission();
    if (!mounted) return;
    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      setState(
        () => _status =
            'Разрешение не получено. Нажмите значок слева от адреса сайта, откройте настройки уведомлений и разрешите их или сбросьте настройку. Затем повторите попытку.',
      );
      return;
    }
    await preparePushWorker(_worker);
    final token = await _messaging.getToken(
      vapidKey: _vapidKey,
      serviceWorkerScriptPath: _worker.toString(),
    );
    if (!mounted) return;
    setState(() {
      _token = token;
      _status = token == null
          ? 'Firebase не вернул токен.'
          : 'Веб-пуши включены. Скопируйте токен для теста в Firebase Console.';
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _status = 'Сбой проверки веб-пушей. $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyToken(String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (mounted) setState(() => _status = 'Токен скопирован.');
  }

  Future<void> _startDiagnostics(String uid) async {
    await startWorkerTimer(_worker, uid);
    if (!mounted) return;
    setState(
      () => _status =
          'Первая метка записана. Сверните окно и проверьте обновление lastIntervalAt в Realtime Database.',
    );
  }

  @override
  void dispose() {
    unawaited(_foreground?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final uid = widget.uid;
    final token = _token;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: !_supported || _busy || _vapidKey.isEmpty
                    ? null
                    : () => _run(_enable),
                child: const Text('Включить веб-пуши'),
              ),
              if (token != null)
                OutlinedButton(
                  onPressed: _busy ? null : () => _run(() => _copyToken(token)),
                  child: const Text('Скопировать FCM-токен'),
                ),
              if (token != null && uid != null)
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() => _startDiagnostics(uid)),
                  child: const Text('Проверить таймер worker'),
                ),
            ],
          ),
          if (_vapidKey.isEmpty)
            const Text(
              'Для веб-пушей задайте FIREBASE_WEB_VAPID_KEY при сборке.',
            ),
          if (_status case final status?) Text(status),
          if (_lastMessage case final message?)
            Text('Последний веб-пуш · $message'),
        ],
      ),
    );
  }
}
