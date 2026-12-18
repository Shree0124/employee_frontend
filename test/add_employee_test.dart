import 'dart:convert';

import 'package:employee_management/main.dart';
import 'package:employee_management/services/employee_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures.dart';

/// SPEC.md §6.2 #3, AC15: FAB → Add screen → POST → back to a refreshed list.
void main() {
  late List<http.Request> requests;

  Future<void> pumpApp(
    WidgetTester tester,
    http.Response Function(http.Request) onPost,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    requests = [];

    await tester.pumpWidget(
      EmployeeApp(
        api: EmployeeApi(
          baseUrl: 'http://api.test/api',
          client: mockClient(
            requests,
            (req) => req.method == 'POST'
                ? onPost(req)
                : jsonResponse(sampleResponse),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openAddScreen(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('add-employee-fab')));
    await tester.pumpAndSettle();
    expect(find.text('Add employee'), findsWidgets);
  }

  Future<void> fillForm(
    WidgetTester tester, {
    String email = 'neha@zylu.test',
  }) async {
    await tester.enterText(
      find.byKey(const ValueKey('field-name')),
      'Neha Kapoor',
    );
    await tester.enterText(find.byKey(const ValueKey('field-email')), email);
    await tester.enterText(
      find.byKey(const ValueKey('field-designation')),
      'Data Analyst',
    );
    await tester.enterText(
      find.byKey(const ValueKey('field-department')),
      'Finance',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('field-joining-date')),
    );
    await tester.tap(find.byKey(const ValueKey('field-joining-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK')); // picker defaults to today
    await tester.pumpAndSettle();
  }

  String todayIso() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  testWidgets('FAB opens the form; saving posts it and refreshes the list', (
    tester,
  ) async {
    await pumpApp(
      tester,
      (req) => jsonResponse({
        'data': {
          ...employeeJson('emp_013', 'Neha Kapoor', years: 0),
          ...jsonDecode(req.body) as Map<String, dynamic>,
        },
      }, 201),
    );

    await openAddScreen(tester);
    await fillForm(tester);
    // Live preview shows the typed name.
    expect(find.text('NK'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('save-employee')));
    await tester.pumpAndSettle();

    final post = requests.singleWhere((r) => r.method == 'POST');
    expect(post.url.toString(), 'http://api.test/api/employees');
    expect(jsonDecode(post.body), {
      'name': 'Neha Kapoor',
      'email': 'neha@zylu.test',
      'designation': 'Data Analyst',
      'department': 'Finance',
      'joining_date': todayIso(),
      'is_active': true,
    });

    // Back on the list, with a confirmation and a fresh fetch.
    expect(find.byKey(const ValueKey('add-employee-fab')), findsOneWidget);
    expect(find.text('Added Neha Kapoor'), findsOneWidget);
    expect(requests.where((r) => r.method == 'GET'), hasLength(2));
  });

  testWidgets('empty form shows field errors and does not call the API', (
    tester,
  ) async {
    await pumpApp(tester, (_) => fail('should not POST'));
    await openAddScreen(tester);

    await tester.tap(find.byKey(const ValueKey('save-employee')));
    await tester.pumpAndSettle();

    expect(find.text('Name is required'), findsOneWidget);
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Designation is required'), findsOneWidget);
    expect(find.text('Department is required'), findsOneWidget);
    expect(find.text('Joining date is required'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('field-email')),
      'not-an-email',
    );
    await tester.tap(find.byKey(const ValueKey('save-employee')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
  });

  testWidgets(
    'server 422 error appears under the email field and stays on the form',
    (tester) async {
      await pumpApp(
        tester,
        (_) => jsonResponse({
          'message': 'An employee with this email already exists.',
          'errors': {
            'email': ['An employee with this email already exists.'],
          },
        }, 422),
      );

      await openAddScreen(tester);
      await fillForm(tester, email: 'vikram@zylu.test');
      await tester.tap(find.byKey(const ValueKey('save-employee')));
      await tester.pumpAndSettle();

      expect(
        find.text('An employee with this email already exists.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('save-employee')),
        findsOneWidget,
      ); // still on the form

      // Editing the field clears the server error.
      await tester.enterText(
        find.byKey(const ValueKey('field-email')),
        'neha@zylu.test',
      );
      await tester.pump();
      expect(
        find.text('An employee with this email already exists.'),
        findsNothing,
      );
    },
  );
}
