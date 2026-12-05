import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:students_lab/controllers/students_controller.dart';
import 'package:students_lab/main.dart';

void main() {
  tearDown(Get.reset);

  testWidgets(
      'Отображается заголовок, GetX-режим, pushNamed и FutureBuilder<String> (3 сек)',
      (WidgetTester tester) async {
    await tester.pumpWidget(const StudentsApp());

    expect(find.text('Студенты'), findsOneWidget);
    expect(find.text('Firebase · без Realtime (HTTP)'), findsOneWidget);
    expect(find.text('Отправить пуш-уведомление'), findsOneWidget);
    expect(find.text('Локальная демонстрация'), findsNothing);

    final navButton = find.text('Экран FutureBuilder (pushNamed)');
    await tester.scrollUntilVisible(
      navButton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(navButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('FutureBuilder и pushNamed'), findsOneWidget);
    expect(
      find.textContaining('snapshot.connectionState == waiting'),
      findsOneWidget,
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(
      find.textContaining('Готово! Future<String> завершился через 3 секунды.'),
      findsOneWidget,
    );
  });

  test('StudentsController обновляет .obs состояние через HTTP GET и POST',
      () async {
    late Uri lastGetUri;
    late Map<String, dynamic> postedBody;

    final mockClient = MockClient((request) async {
      if (request.method == 'GET') {
        lastGetUri = request.url;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              '-O1': {'name': 'Иван', 'major': 'ИВТ', 'gradYear': 2026},
              '-O2': {'name': 'Анна', 'major': 'ПИ', 'gradYear': 2027},
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.method == 'POST') {
        postedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{"name":"-O3"}', 200);
      }
      return http.Response('Method not allowed', 405);
    });

    final controller = StudentsController(httpClient: mockClient);

    await controller.fetchStudentsByHttp(idToken: 'test-token');
    expect(lastGetUri.path, endsWith('/lab_students.json'));
    expect(lastGetUri.queryParameters['auth'], 'test-token');
    expect(controller.rows.length, 2);
    expect(controller.rows.first['name'], 'Анна');
    expect(controller.httpStatus.value, contains('HTTP GET 200'));
    expect(controller.dataStatus.value, 'Записей: 2');

    await controller.createStudentByHttp(
      {'name': 'Олег', 'major': 'ФИИТ', 'gradYear': 2028},
      idToken: 'test-token',
    );
    expect(postedBody['name'], 'Олег');
    expect(postedBody['gradYear'], 2028);
    expect(controller.httpStatus.value, contains('HTTP POST 200'));

    controller.onClose();
  });
}
