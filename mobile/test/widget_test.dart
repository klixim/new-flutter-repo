import 'package:flutter_test/flutter_test.dart';

import 'package:students_lab/main.dart';

void main() {
  testWidgets('Отображается заголовок и выбор режима Firebase без локальной демонстрации',
      (WidgetTester tester) async {
    await tester.pumpWidget(const StudentsApp());

    expect(find.text('Студенты'), findsOneWidget);
    expect(find.text('Firebase · без Realtime'), findsOneWidget);
    expect(find.text('Локальная демонстрация'), findsNothing);
  });
}
