import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'controllers/students_controller.dart';
import 'screens/future_demo_page.dart';
import 'screens/web_push_controls.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const details = '/details';
}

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
    return GetMaterialApp(
      title: 'Студенты · Firebase',
      debugShowCheckedModeBanner: false,
      initialBinding: BindingsBuilder(() {
        Get.put(StudentsController(initError: initError));
      }),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF154D3D),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F5F3),
      ),
      initialRoute: AppRoutes.home,
      routes: {
        AppRoutes.home: (_) => const StudentsPage(),
        AppRoutes.details: (_) => const FutureDemoPage(),
      },
    );
  }
}

class StudentsPage extends GetView<StudentsController> {
  const StudentsPage({super.key});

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
                  'Добавьте студента и сравните HTTP-обновление (REST API + GetX) со списком, который синхронизируется в реальном времени через Firebase Realtime Database.',
                ),
                const SizedBox(height: 12),
                _sectionCard(
                  child: Obx(
                    () => Column(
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
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: controller.mode.value,
                              isExpanded: true,
                              items: List.generate(
                                StudentsController.modes.length,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text(StudentsController.modes[i]),
                                ),
                              ),
                              onChanged: controller.busy.value
                                  ? null
                                  : controller.changeMode,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          StudentsController
                              .modeDescriptions[controller.mode.value],
                          style: const TextStyle(color: Color(0xFF385C50)),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Для проверки Realtime откройте две вкладки. Добавьте запись в одной и сравните списки.',
                        ),
                      ],
                    ),
                  ),
                ),
                _sectionCard(
                  child: Obx(() {
                    final currentAccount = controller.account.value;
                    final isBusy = controller.busy.value;
                    final currentMessage = controller.message.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Авторизация',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        if (!controller.configured)
                          const Text(
                            'Добавьте настройки подключения Firebase согласно README.',
                          ),
                        if (controller.configured && currentAccount == null)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final entry
                                  in StudentsController.providers.entries)
                                OutlinedButton(
                                  onPressed: isBusy
                                      ? null
                                      : () => controller.run(
                                            () => controller.login(entry.key),
                                          ),
                                  child: Text(entry.value),
                                ),
                            ],
                          ),
                        if (currentAccount != null)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                currentAccount,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              if (kIsWeb &&
                                  !controller.githubLinked.value &&
                                  !controller.isAnonymousUser.value)
                                OutlinedButton(
                                  onPressed: isBusy
                                      ? null
                                      : () => controller
                                          .run(controller.linkGithub),
                                  child: const Text('Привязать GitHub'),
                                ),
                              OutlinedButton(
                                onPressed: isBusy
                                    ? null
                                    : () => controller
                                        .run(() => controller.auth.signOut()),
                                child: const Text('Выйти'),
                              ),
                            ],
                          ),
                        if (isBusy) ...[
                          const SizedBox(height: 12),
                          const LinearProgressIndicator(),
                        ],
                        if (currentMessage != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            currentMessage,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ] else if (controller.configured) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'Подключено к Firebase (Реальная БД · GetX + HTTP)',
                            style: TextStyle(color: Color(0xFF385C50)),
                          ),
                        ],
                      ],
                    );
                  }),
                ),
                Obx(() {
                  if (controller.account.value == null) {
                    return const SizedBox.shrink();
                  }
                  final isBusy = controller.busy.value;
                  final status = controller.dataStatus.value;
                  final httpInfo = controller.httpStatus.value;
                  final studentRows = controller.rows.toList();
                  return _sectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Список студентов',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Form(
                          key: controller.form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: controller.nameController,
                                maxLength: 100,
                                decoration: const InputDecoration(
                                  labelText: 'Имя',
                                  border: OutlineInputBorder(),
                                ),
                                validator: controller.requiredText,
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: controller.majorController,
                                maxLength: 120,
                                decoration: const InputDecoration(
                                  labelText: 'Специальность',
                                  border: OutlineInputBorder(),
                                ),
                                validator: controller.requiredText,
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: controller.yearController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Год выпуска',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (text) {
                                  final value =
                                      int.tryParse(text?.trim() ?? '');
                                  return value == null ||
                                          value < 1900 ||
                                          value > 2200
                                      ? 'От 1900 до 2200'
                                      : null;
                                },
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: isBusy
                                    ? null
                                    : () => controller.run(controller.insert),
                                child: const Text('Добавить студента'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: isBusy
                              ? null
                              : () => controller.run(controller.refreshViaHttp),
                          child: const Text('Обновить список (HTTP GET)'),
                        ),
                        if (httpInfo != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            httpInfo,
                            style: const TextStyle(
                              color: Color(0xFF154D3D),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        if (status != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            status,
                            style: const TextStyle(color: Color(0xFF385C50)),
                          ),
                        ],
                        const SizedBox(height: 8),
                        for (final row in studentRows)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${row['name'] ?? ''}'),
                            subtitle: Text(
                              '${row['major'] ?? ''}, выпуск ${row['gradYear'] ?? ''}',
                            ),
                          ),
                      ],
                    ),
                  );
                }),
                _sectionCard(
                  child: Obx(
                    () => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Уведомления и навигация',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (!kIsWeb)
                              OutlinedButton(
                                onPressed: controller.sendTestNotification,
                                child: const Text('Отправить пуш-уведомление'),
                              ),
                            FilledButton.tonal(
                              onPressed: () => Navigator.of(context)
                                  .pushNamed(AppRoutes.details),
                              child: const Text(
                                'Экран FutureBuilder (pushNamed)',
                              ),
                            ),
                          ],
                        ),
                        if (kIsWeb && controller.configured)
                          WebPushControls(uid: controller.uid.value),
                        if (controller.notificationStatus.value != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            controller.notificationStatus.value!,
                            style: const TextStyle(color: Color(0xFF385C50)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
