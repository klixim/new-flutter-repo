import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? initError;
  if (databaseUrl.isNotEmpty) {
    try {
      if (kIsWeb) {
        await Firebase.initializeApp(options: webFirebaseOptions);
      } else {
        try {
          await Firebase.initializeApp();
        } catch (_) {
          await Firebase.initializeApp(options: webFirebaseOptions);
        }
      }
    } catch (error) {
      initError = error.toString();
    }
  }
  runApp(StudentsApp(initError: initError));
}

class StudentsApp extends StatelessWidget {
  const StudentsApp({super.key, this.initError});

  final String? initError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Студенты · Firebase',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF154D3D),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F5F3),
      ),
      home: StudentsPage(initError: initError),
    );
  }
}

class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key, this.initError});

  final String? initError;

  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  static const modes = [
    'Firebase · без Realtime',
    'Firebase · с Realtime',
  ];
  static const modeDescriptions = [
    'get() и push() — ручное чтение и добавление',
    'push() + подписка onValue() — мгновенное обновление списка',
  ];
  static const providers = {
    'github': 'GitHub',
    'google': 'Google / Gmail',
    'anonymous': 'Анонимный вход (гость)',
  };

  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final major = TextEditingController();
  final year = TextEditingController();
  int mode = 0, view = 0, request = 0;
  bool busy = false;
  bool githubLinked = false;
  bool isAnonymousUser = false;
  String? account, uid, message, dataStatus;
  List<Map<String, dynamic>> rows = [];
  StreamSubscription<dynamic>? authChanges, dataChanges;
  Future<void>? googleInit;

  bool get live => mode == 1;
  bool get configured => databaseUrl.isNotEmpty && Firebase.apps.isNotEmpty;
  fb.FirebaseAuth get auth => fb.FirebaseAuth.instance;
  DatabaseReference get students =>
      FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: databaseUrl)
          .ref('lab_students');
  Query get latest => students.limitToLast(100);

  @override
  void initState() {
    super.initState();
    message = widget.initError;
    observe();
  }

  void stopData() {
    unawaited(dataChanges?.cancel());
    dataChanges = null;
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
    unawaited(authChanges?.cancel());
    final selected = mode;
    if (!configured) return;
    authChanges = auth.authStateChanges().listen((user) {
      if (!mounted || mode != selected) return;
      if (user == null) {
        showAccount(null, '', linkedGithub: false, anonymous: false);
      } else {
        final hasGithub = user.providerData.any((p) => p.providerId == 'github.com');
        showAccount(
          user.uid,
          _formatUserLabel(user),
          linkedGithub: hasGithub,
          anonymous: user.isAnonymous,
        );
      }
    }, onError: showError);
  }

  void showAccount(
    String? id,
    String label, {
    required bool linkedGithub,
    required bool anonymous,
  }) {
    if (uid == id) {
      if (id != null && mounted) {
        setState(() {
          account = label;
          githubLinked = linkedGithub;
          isAnonymousUser = anonymous;
        });
      }
      return;
    }
    stopData();
    final current = ++view;
    setState(() {
      uid = id;
      account = id == null ? null : label;
      githubLinked = linkedGithub;
      isAnonymousUser = anonymous;
      rows = [];
      dataStatus = id == null ? null : 'Загрузка…';
    });
    if (id == null) return;
    if (live) {
      dataChanges = latest.onValue.listen((event) {
        if (mounted && view == current) {
          request++;
          final decoded = decode(event.snapshot);
          setState(() {
            rows = decoded;
            dataStatus = decoded.isEmpty
                ? 'Список пока пуст.'
                : 'Записей: ${decoded.length}';
          });
        }
      }, onError: (Object error) {
        if (view == current) showError(error);
      });
    } else {
      unawaited(refresh());
    }
  }

  List<Map<String, dynamic>> decode(DataSnapshot snapshot) => snapshot.children
      .where((child) => child.value is Map)
      .map((child) => Map<String, dynamic>.from(child.value as Map))
      .toList()
      .reversed
      .toList();

  Future<void> refresh() async {
    if (!configured) return;
    final current = view, read = ++request;
    try {
      final records = decode(await latest.get());
      if (mounted && view == current && request == read) {
        setState(() {
          rows = records;
          dataStatus = records.isEmpty
              ? 'Список пока пуст.'
              : 'Записей: ${records.length}';
        });
      }
    } catch (error) {
      if (view == current && request == read) showError(error);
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
    if (mounted) setState(() => message = _formatError(error));
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await task();
    } catch (error) {
      showError(error);
    } finally {
      if (mounted) setState(() => busy = false);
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
      await (googleInit ??= GoogleSignIn.instance.initialize(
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
      if (updated != null && mounted) {
        setState(() {
          account = _formatUserLabel(updated);
          githubLinked = updated.providerData.any((p) => p.providerId == 'github.com');
          message = 'GitHub привязан. Теперь можно входить через GitHub или Google.';
        });
      }
    } else {
      await current.linkWithProvider(fb.GithubAuthProvider());
    }
  }

  Future<void> insert() async {
    if (!form.currentState!.validate()) return;
    final current = view;
    final row = {
      'name': name.text.trim(),
      'major': major.text.trim(),
      'gradYear': int.parse(year.text.trim()),
    };
    await students.push().set(row);
    if (!mounted || current != view) return;
    name.clear();
    major.clear();
    year.clear();
    if (!live) await refresh();
  }

  @override
  void dispose() {
    view++;
    stopData();
    unawaited(authChanges?.cancel());
    name.dispose();
    major.dispose();
    year.dispose();
    super.dispose();
  }

  Widget _sectionCard({required Widget child}) => Card(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFC8D9D1)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'ПРАКТИКА ПО МОБИЛЬНОЙ И ВЕБ-РАЗРАБОТКЕ',
                  style: TextStyle(
                    color: Color(0xFF385C50),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Студенты',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF17312A),
                      ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Добавьте студента и сравните ручное обновление со списком, который синхронизируется в реальном времени через Firebase Realtime Database.',
                ),
                const SizedBox(height: 12),
                _sectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Вариант работы с базой',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      InputDecorator(
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: mode,
                            isExpanded: true,
                            items: List.generate(
                              modes.length,
                              (i) => DropdownMenuItem(value: i, child: Text(modes[i])),
                            ),
                            onChanged: busy
                                ? null
                                : (value) {
                                    if (value == null || value == mode) return;
                                    stopData();
                                    view++;
                                    setState(() {
                                      mode = value;
                                      uid = null;
                                      account = null;
                                      githubLinked = false;
                                      isAnonymousUser = false;
                                      message = null;
                                      dataStatus = null;
                                      rows = [];
                                    });
                                    observe();
                                  },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        modeDescriptions[mode],
                        style: const TextStyle(color: Color(0xFF385C50)),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Для проверки Realtime откройте две вкладки. Добавьте запись в одной и сравните списки.',
                      ),
                    ],
                  ),
                ),
                _sectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Авторизация',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 12),
                      if (!configured)
                        const Text('Добавьте настройки подключения Firebase согласно README.'),
                      if (configured && account == null)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry in providers.entries)
                              OutlinedButton(
                                onPressed: busy ? null : () => run(() => login(entry.key)),
                                child: Text(entry.value),
                              ),
                          ],
                        ),
                      if (account != null)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              account!,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            if (kIsWeb && !githubLinked && !isAnonymousUser)
                              OutlinedButton(
                                onPressed: busy ? null : () => run(linkGithub),
                                child: const Text('Привязать GitHub'),
                              ),
                            OutlinedButton(
                              onPressed: busy ? null : () => run(() => auth.signOut()),
                              child: const Text('Выйти'),
                            ),
                          ],
                        ),
                      if (busy) ...[
                        const SizedBox(height: 12),
                        const LinearProgressIndicator(),
                      ],
                      if (message != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          message!,
                          style: TextStyle(color: Theme.of(context).colorScheme.error),
                        ),
                      ] else if (configured) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Подключено к Firebase (Реальная БД)',
                          style: TextStyle(color: Color(0xFF385C50)),
                        ),
                      ],
                    ],
                  ),
                ),
                if (account != null)
                  _sectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Список студентов',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 12),
                        Form(
                          key: form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: name,
                                maxLength: 100,
                                decoration: const InputDecoration(
                                  labelText: 'Имя',
                                  border: OutlineInputBorder(),
                                ),
                                validator: requiredText,
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: major,
                                maxLength: 120,
                                decoration: const InputDecoration(
                                  labelText: 'Специальность',
                                  border: OutlineInputBorder(),
                                ),
                                validator: requiredText,
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: year,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Год выпуска',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (text) {
                                  final value = int.tryParse(text?.trim() ?? '');
                                  return value == null || value < 1900 || value > 2200
                                      ? 'От 1900 до 2200'
                                      : null;
                                },
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: busy ? null : () => run(insert),
                                child: const Text('Добавить студента'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: busy ? null : refresh,
                          child: const Text('Обновить список'),
                        ),
                        if (dataStatus != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            dataStatus!,
                            style: const TextStyle(color: Color(0xFF385C50)),
                          ),
                        ],
                        const SizedBox(height: 8),
                        for (final row in rows)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${row['name'] ?? ''}'),
                            subtitle: Text(
                              '${row['major'] ?? ''}, выпуск ${row['gradYear'] ?? ''}',
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? requiredText(String? value) =>
      (value ?? '').trim().isEmpty ? 'Заполните поле' : null;
}
