// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/students_controller.dart';

/// Второй экран, открываемый через Navigator.pushNamed, с демонстрацией `FutureBuilder<String>`.
class FutureDemoPage extends StatefulWidget {
  const FutureDemoPage({super.key});

  @override
  State<FutureDemoPage> createState() => _FutureDemoPageState();
}

class _FutureDemoPageState extends State<FutureDemoPage> {
  late Future<String> _statusFuture;

  @override
  void initState() {
    super.initState();
    _statusFuture = _loadDelayedStatus();
  }

  /// Функция с типом `Future<String>`: имитирует работу 3 секунды через `Future.delayed` и возвращает строку.
  Future<String> _loadDelayedStatus() async {
    await Future<void>.delayed(const Duration(seconds: 3));
    final controller = Get.find<StudentsController>();
    final count = controller.rows.length;
    return 'Готово! Future<String> завершился через 3 секунды. Загружено студентов: $count.';
  }

  void _reload() {
    setState(() {
      _statusFuture = _loadDelayedStatus();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FutureBuilder и pushNamed'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF17312A),
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFC8D9D1)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Демонстрация FutureBuilder<String>',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        FutureBuilder<String>(
                          future: _statusFuture,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Row(
                                children: [
                                  SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'snapshot.connectionState == waiting: выполняем Future.delayed (3 секунды)…',
                                    ),
                                  ),
                                ],
                              );
                            }
                            if (snapshot.hasError) {
                              return Text(
                                'snapshot.hasError: ${snapshot.error}',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              );
                            }
                            if (snapshot.hasData) {
                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE7F2ED),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  snapshot.data!,
                                  style: const TextStyle(
                                    color: Color(0xFF154D3D),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            }
                            return const Text('Нет данных.');
                          },
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton(
                              onPressed: _reload,
                              child: const Text('Повторить Future (3 сек)'),
                            ),
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Назад (Navigator.pop)'),
                            ),
                          ],
                        ),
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
