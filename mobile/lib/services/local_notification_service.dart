import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Сервис локальных push-уведомлений (Android, iOS и браузер через Web Notification API).
class LocalNotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  int _nextId = 1;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings();
    const webSettings = WebInitializationSettings();
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      web: webSettings,
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  /// Запрашивает разрешение (в браузере вызывать только по клику пользователя) и отправляет уведомление.
  Future<String> showNotification({
    required String title,
    required String body,
    bool requestPermissionIfNeeded = true,
  }) async {
    await _ensureInitialized();

    if (kIsWeb) {
      final webPlugin = _plugin.resolvePlatformSpecificImplementation<
          WebFlutterLocalNotificationsPlugin>();
      if (webPlugin == null) {
        return 'Web-плагин уведомлений недоступен в этом окружении.';
      }
      var status = webPlugin.permissionStatus;
      if (status != WebNotificationPermission.granted) {
        if (!requestPermissionIfNeeded) {
          return 'Разрешение на уведомления в браузере ещё не выдано.';
        }
        final granted = await webPlugin.requestNotificationsPermission();
        status = webPlugin.permissionStatus;
        if (granted != true && status != WebNotificationPermission.granted) {
          return 'Браузер не разрешил показ уведомлений (статус: ${status.name}).';
        }
      }
    } else if (requestPermissionIfNeeded) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    }

    final webDetails = WebNotificationDetails(
      iconUrl: kIsWeb ? Uri.base.resolve('icons/Icon-192.png') : null,
    );
    const androidDetails = AndroidNotificationDetails(
      'students_channel',
      'Уведомления о студентах',
      channelDescription: 'Локальные push-уведомления приложения Студенты',
      importance: Importance.max,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails();

    final details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
      web: webDetails,
    );

    await _plugin.show(
      id: _nextId++,
      title: title,
      body: body,
      notificationDetails: details,
    );
    return kIsWeb
        ? 'Уведомление отправлено в браузер!'
        : 'Локальное push-уведомление показано!';
  }
}
