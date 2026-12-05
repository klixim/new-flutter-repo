import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../services/local_notification_service.dart';

const databaseUrl = String.fromEnvironment(
  'FIREBASE_DATABASE_URL',
  defaultValue: 'https://students-reg-90638-default-rtdb.europe-west1.firebasedatabase.app',
);
const googleClient = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

const webFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyB8RLls5USRKP4wvOuVI8NHUh-QbbNl97s',
  appId: '1:1014384826693:web:8abb34d641d5347b32062c',
  messagingSenderId: '1014384826693',
  projectId: 'students-reg-90638',
  authDomain: 'students-reg-90638.firebaseapp.com',
  storageBucket: 'students-reg-90638.firebasestorage.app',
  databaseURL: databaseUrl,
);

/// Управляет состоянием приложения через GetX (`.obs`) и HTTP-запросами к Firebase RTDB.
class StudentsController extends GetxController {
  StudentsController({
    this.initError,
    http.Client? httpClient,
    LocalNotificationService? notifications,
  })  : _ownsHttpClient = httpClient == null,
        _httpClient = httpClient ?? http.Client(),
        _notifications = notifications ?? LocalNotificationService();

  static const modes = [
    'Firebase · без Realtime (HTTP)',
    'Firebase · с Realtime',
  ];
  static const modeDescriptions = [
    'HTTP GET и HTTP POST к Firebase REST API — ручное обновление списка',
    'push() + подписка onValue() — мгновенная синхронизация в реальном времени',
  ];
  static const providers = {
    'github': 'GitHub',
    'google': 'Google / Gmail',
    'anonymous': 'Анонимный вход (гость)',
  };

  final String? initError;
  final bool _ownsHttpClient;
  final http.Client _httpClient;
  final LocalNotificationService _notifications;

  final form = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final majorController = TextEditingController();
  final yearController = TextEditingController();

  final mode = 0.obs;
  final busy = false.obs;
  final githubLinked = false.obs;
  final isAnonymousUser = false.obs;
  final account = RxnString();
  final uid = RxnString();
  final message = RxnString();
  final dataStatus = RxnString();
  final httpStatus = RxnString();
  final notificationStatus = RxnString();
  final rows = <Map<String, dynamic>>[].obs;

  int _view = 0;
  int _request = 0;
  StreamSubscription<dynamic>? _authChanges;
  StreamSubscription<dynamic>? _dataChanges;
  Future<void>? _googleInit;

  bool get live => mode.value == 1;
  bool get configured => databaseUrl.isNotEmpty && Firebase.apps.isNotEmpty;
  fb.FirebaseAuth get auth => fb.FirebaseAuth.instance;
  DatabaseReference get students =>
      FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: databaseUrl)
          .ref('lab_students');
  Query get latest => students.limitToLast(100);

  @override
  void onInit() {
    super.onInit();
    message.value = initError;
    observe();
  }

  void stopData() {
    unawaited(_dataChanges?.cancel());
    _dataChanges = null;
  }

  void changeMode(int? value) {
    if (value == null || value == mode.value || busy.value) return;
    stopData();
    _view++;
    mode.value = value;
    uid.value = null;
    account.value = null;
    githubLinked.value = false;
    isAnonymousUser.value = false;
    message.value = null;
    dataStatus.value = null;
    httpStatus.value = null;
    rows.clear();
    observe();
  }

  String _formatUserLabel(fb.User user) {
    final display = user.displayName?.trim();
    if (display != null && display.isNotEmpty) return display;
    for (final info in user.providerData) {
      final providerName = info.displayName?.trim();
      if (providerName != null && providerName.isNotEmpty) return providerName;
    }
    final email = user.email?.trim();
    if (email != null && email.isNotEmpty) return email;
    if (user.isAnonymous) {
      final shortId = user.uid.length >= 6 ? user.uid.substring(0, 6) : user.uid;
      return 'Гость ($shortId)';
    }
    return 'Пользователь';
  }

  void observe() {
    unawaited(_authChanges?.cancel());
    final selected = mode.value;
    if (!configured) return;
    _authChanges = auth.authStateChanges().listen((user) {
      if (isClosed || mode.value != selected) return;
      if (user == null) {
        _showAccount(null, '', linkedGithub: false, anonymous: false);
      } else {
        final hasGithub =
            user.providerData.any((p) => p.providerId == 'github.com');
        _showAccount(
          user.uid,
          _formatUserLabel(user),
          linkedGithub: hasGithub,
          anonymous: user.isAnonymous,
        );
      }
    }, onError: showError);
  }

  void _showAccount(
    String? id,
    String label, {
    required bool linkedGithub,
    required bool anonymous,
  }) {
    if (uid.value == id) {
      if (id != null && !isClosed) {
        account.value = label;
        githubLinked.value = linkedGithub;
        isAnonymousUser.value = anonymous;
      }
      return;
    }
    stopData();
    final current = ++_view;
    uid.value = id;
    account.value = id == null ? null : label;
    githubLinked.value = linkedGithub;
    isAnonymousUser.value = anonymous;
    httpStatus.value = null;
    rows.clear();
    dataStatus.value = id == null ? null : 'Загрузка…';

    if (id == null) return;
    if (live) {
      _dataChanges = latest.onValue.listen((event) {
        if (!isClosed && _view == current) {
          _request++;
          final decoded = decodeSnapshot(event.snapshot);
          rows.assignAll(decoded);
          dataStatus.value = decoded.isEmpty
              ? 'Список пока пуст.'
              : 'Записей: ${decoded.length}';
        }
      }, onError: (Object error) {
        if (_view == current) showError(error);
      });
    } else {
      unawaited(refreshViaHttp());
    }
  }

  List<Map<String, dynamic>> decodeSnapshot(DataSnapshot snapshot) =>
      snapshot.children
          .where((child) => child.value is Map)
          .map((child) => Map<String, dynamic>.from(child.value as Map))
          .toList()
          .reversed
          .toList();

  /// Формирует URI для REST API Firebase Realtime Database.
  Uri buildRestUri({String? idToken, bool queryLatest = false}) {
    final base = Uri.parse(databaseUrl);
    final normalizedPath = base.path.replaceAll(RegExp(r'/+$'), '');
    final query = <String, String>{};
    if (idToken != null && idToken.isNotEmpty) {
      query['auth'] = idToken;
    }
    if (queryLatest) {
      query['orderBy'] = r'"$key"';
      query['limitToLast'] = '100';
    }
    return base.replace(
      path: '$normalizedPath/lab_students.json',
      queryParameters: query.isEmpty ? null : query,
    );
  }

  /// Декодирует JSON-ответ Firebase Realtime Database REST API.
  static List<Map<String, dynamic>> decodeRestBody(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty || trimmed == 'null') return const [];
    final decoded = jsonDecode(trimmed);
    if (decoded is! Map) return const [];
    final entries = decoded.entries
        .where((entry) => entry.value is Map)
        .map(
          (entry) => MapEntry(
            entry.key.toString(),
            Map<String, dynamic>.from(entry.value as Map),
          ),
        )
        .toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    return entries.map((entry) => entry.value).toList();
  }

  /// Загружает список студентов через HTTP GET-запрос к REST API Firebase.
  Future<void> fetchStudentsByHttp({String? idToken}) async {
    final current = _view;
    final read = ++_request;
    final uri = buildRestUri(idToken: idToken, queryLatest: true);
    final response =
        await _httpClient.get(uri).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'HTTP GET ${response.statusCode}: ${utf8.decode(response.bodyBytes)}',
      );
    }
    final records = decodeRestBody(utf8.decode(response.bodyBytes));
    if (!isClosed && _view == current && _request == read) {
      httpStatus.value = 'HTTP GET ${response.statusCode} · /lab_students.json';
      rows.assignAll(records);
      dataStatus.value =
          records.isEmpty ? 'Список пока пуст.' : 'Записей: ${records.length}';
    }
  }

  /// Отправляет нового студента через HTTP POST-запрос к REST API Firebase.
  Future<void> createStudentByHttp(
    Map<String, dynamic> row, {
    String? idToken,
  }) async {
    final uri = buildRestUri(idToken: idToken);
    final response = await _httpClient
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(row),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('HTTP POST ${response.statusCode}: ${response.body}');
    }
    if (!isClosed) {
      httpStatus.value = 'HTTP POST ${response.statusCode} · /lab_students.json';
    }
  }

  Future<void> refreshViaHttp() async {
    if (!configured) return;
    try {
      final token = await auth.currentUser?.getIdToken();
      await fetchStudentsByHttp(idToken: token);
    } catch (error) {
      showError(error);
    }
  }

  String _formatError(Object error) {
    if (error is fb.FirebaseAuthException) {
      switch (error.code) {
        case 'account-exists-with-different-credential':
          return 'Этот email уже зарегистрирован в Firebase. Войдите прежним способом (например Google) и нажмите «Привязать GitHub».';
        case 'unauthorized-domain':
          return 'Домен не авторизован в Firebase. Откройте Authentication → Settings → Authorized domains и добавьте текущий домен.';
        case 'popup-closed-by-user':
          return 'Окно входа было закрыто до завершения.';
        case 'operation-not-allowed':
          return 'Этот провайдер входа не включён в Firebase Console (Authentication → Sign-in method).';
      }
      return error.message ?? error.code;
    }
    return error.toString();
  }

  void showError(Object error) {
    if (!isClosed) message.value = _formatError(error);
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy.value) return;
    busy.value = true;
    message.value = null;
    try {
      await task();
    } catch (error) {
      showError(error);
    } finally {
      if (!isClosed) busy.value = false;
    }
  }

  Future<void> login(String provider) async {
    if (provider == 'anonymous') {
      await auth.signInAnonymously();
      return;
    }
    if (kIsWeb) {
      final authProvider = provider == 'google'
          ? fb.GoogleAuthProvider() as fb.AuthProvider
          : fb.GithubAuthProvider();
      await auth.signInWithPopup(authProvider);
      return;
    }
    if (provider == 'google') {
      await (_googleInit ??= GoogleSignIn.instance.initialize(
        serverClientId: googleClient.isEmpty ? null : googleClient,
      ));
      final user = await GoogleSignIn.instance.authenticate();
      await auth.signInWithCredential(fb.GoogleAuthProvider.credential(
        idToken: user.authentication.idToken,
      ));
    } else {
      await auth.signInWithProvider(fb.GithubAuthProvider());
    }
  }

  Future<void> linkGithub() async {
    final current = auth.currentUser;
    if (current == null) return;
    if (kIsWeb) {
      final credential = await current.linkWithPopup(fb.GithubAuthProvider());
      final updated = credential.user;
      if (updated != null && !isClosed) {
        account.value = _formatUserLabel(updated);
        githubLinked.value =
            updated.providerData.any((p) => p.providerId == 'github.com');
        message.value =
            'GitHub привязан. Теперь можно входить через GitHub или Google.';
      }
    } else {
      await current.linkWithProvider(fb.GithubAuthProvider());
    }
  }

  Future<void> insert() async {
    if (!form.currentState!.validate()) return;
    final current = _view;
    final row = {
      'name': nameController.text.trim(),
      'major': majorController.text.trim(),
      'gradYear': int.parse(yearController.text.trim()),
    };
    if (live) {
      await students.push().set(row);
    } else {
      final token = await auth.currentUser?.getIdToken();
      await createStudentByHttp(row, idToken: token);
      if (isClosed || current != _view) return;
      await fetchStudentsByHttp(idToken: token);
    }
    if (isClosed || current != _view) return;
    nameController.clear();
    majorController.clear();
    yearController.clear();
    try {
      await _notifications.showNotification(
        title: 'Студент добавлен',
        body: '${row['name']} (${row['major']}, выпуск ${row['gradYear']})',
        requestPermissionIfNeeded: false,
      );
    } catch (_) {}
  }

  Future<void> sendTestNotification() async {
    try {
      final result = await _notifications.showNotification(
        title: 'Студенты · Firebase',
        body: 'Локальное push-уведомление работает (записей: ${rows.length}).',
      );
      if (!isClosed) notificationStatus.value = result;
    } catch (error) {
      if (!isClosed) notificationStatus.value = error.toString();
    }
  }

  String? requiredText(String? value) =>
      (value ?? '').trim().isEmpty ? 'Заполните поле' : null;

  @override
  void onClose() {
    _view++;
    stopData();
    unawaited(_authChanges?.cancel());
    nameController.dispose();
    majorController.dispose();
    yearController.dispose();
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    super.onClose();
  }
}
