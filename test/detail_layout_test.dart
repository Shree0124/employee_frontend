import 'package:employee_management/models/employee.dart';
import 'package:employee_management/screens/employee_detail_screen.dart';
import 'package:employee_management/services/employee_api.dart';
import 'package:employee_management/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

/// Regression: the detail header must never overflow, on small phones, with
/// a status bar, with larger system text, or while collapsing.
void main() {
  final employee = Employee.fromJson(
    employeeJson('emp_001', 'Aarav Sharma', highlighted: true, years: 10),
  );

  for (final (label, size, scale) in [
    ('small phone', const Size(360, 690), 1.0),
    ('typical phone', const Size(393, 852), 1.0),
    ('large text', const Size(393, 852), 1.3),
    ('small phone + large text', const Size(360, 690), 1.3),
  ]) {
    testWidgets('header fits: $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 32); // status bar
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: EmployeeDetailScreen(
              employee: employee,
              api: EmployeeApi(
                baseUrl: 'http://api.test/api',
                client: mockClient([], (_) => jsonResponse({})),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Partially and fully collapse the header; overflow errors fail the test.
      for (final dy in [-60.0, -120.0, -400.0]) {
        await tester.drag(find.byType(CustomScrollView), Offset(0, dy));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
