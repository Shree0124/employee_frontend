import 'dart:convert';

import 'package:employee_management/main.dart';
import 'package:employee_management/services/employee_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures.dart';

/// SPEC.md §6.2 #2 status card, AC17.
void main() {
  late List<http.Request> requests;

  Future<void> openDetail(
    WidgetTester tester,
    String name,
    http.Response Function(http.Request) onPatch,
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
            (req) => req.method == 'PATCH'
                ? onPatch(req)
                : jsonResponse(sampleResponse),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  /// Echo the PATCH back as the API would: new is_active, highlight recomputed.
  http.Response patched(http.Request req, Map<String, dynamic> employee) {
    final isActive = (jsonDecode(req.body) as Map)['is_active'] as bool;
    return jsonResponse({
      'data': {
        ...employee,
        'is_active': isActive,
        'is_highlighted': isActive && (employee['years_of_service'] as int) > 5,
      },
    });
  }

  Finder inHeader(Finder f) => find.descendant(
    of: find.byKey(const ValueKey('detail-header')),
    matching: f,
  );

  bool switchValue(WidgetTester tester) =>
      tester.widget<Switch>(find.byKey(const ValueKey('status-switch'))).value;

  testWidgets(
    'deactivating asks first, PATCHes, updates the screen and refreshes the list',
    (tester) async {
      final vikram = employeeJson(
        'emp_1',
        'Vikram Rao',
        highlighted: true,
        years: 14,
      );
      await openDetail(tester, 'Vikram Rao', (req) => patched(req, vikram));

      expect(switchValue(tester), isTrue);
      expect(
        inHeader(find.byKey(const ValueKey('veteran-badge'))),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('status-switch')));
      await tester.pumpAndSettle();
      expect(find.text('Mark Vikram as inactive?'), findsOneWidget);
      expect(
        find.textContaining('lose the green 5+ yrs highlight'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('confirm-deactivate')));
      await tester.pumpAndSettle();

      final patch = requests.singleWhere((r) => r.method == 'PATCH');
      expect(patch.url.toString(), 'http://api.test/api/employees/emp_1');
      expect(jsonDecode(patch.body), {'is_active': false});

      expect(switchValue(tester), isFalse);
      expect(find.text('Marked as inactive · not highlighted'), findsOneWidget);
      expect(
        inHeader(find.byKey(const ValueKey('veteran-badge'))),
        findsNothing,
      );
      expect(find.text('Long-serving team member'), findsNothing);
      expect(find.text('Vikram marked as inactive'), findsOneWidget);

      // Back on the list: it re-fetches.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(requests.where((r) => r.method == 'GET'), hasLength(2));
    },
  );

  testWidgets('cancelling the dialog changes nothing', (tester) async {
    await openDetail(tester, 'Vikram Rao', (_) => fail('should not PATCH'));

    await tester.tap(find.byKey(const ValueKey('status-switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      requests.where((r) => r.method == 'GET'),
      hasLength(1),
      reason: 'no change, no refresh',
    );
  });

  testWidgets('activating applies immediately and restores the highlight', (
    tester,
  ) async {
    final ananya = employeeJson(
      'emp_3',
      'Ananya Iyer',
      active: false,
      years: 12,
    );
    await openDetail(tester, 'Ananya Iyer', (req) => patched(req, ananya));

    expect(switchValue(tester), isFalse);
    await tester.tap(find.byKey(const ValueKey('status-switch')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(jsonDecode(requests.singleWhere((r) => r.method == 'PATCH').body), {
      'is_active': true,
    });
    expect(switchValue(tester), isTrue);
    expect(
      inHeader(find.byKey(const ValueKey('veteran-badge'))),
      findsOneWidget,
    );
    expect(find.text('Long-serving team member'), findsOneWidget);
  });

  testWidgets('a failed save keeps the old status and shows the error', (
    tester,
  ) async {
    await openDetail(
      tester,
      'Ananya Iyer',
      (_) => jsonResponse({
        'message': 'Employee data source is unavailable.',
      }, 503),
    );

    await tester.tap(find.byKey(const ValueKey('status-switch')));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isFalse);
    expect(
      find.text(
        'Could not update status: Employee data source is unavailable.',
      ),
      findsOneWidget,
    );
  });
}
