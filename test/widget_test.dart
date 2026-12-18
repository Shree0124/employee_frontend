import 'package:employee_management/main.dart';
import 'package:employee_management/services/employee_api.dart';
import 'package:employee_management/theme/app_colors.dart';
import 'package:employee_management/widgets/employee_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures.dart';

/// SPEC.md §7 AC10
void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    http.Response Function(http.Request) handler,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      EmployeeApp(
        api: EmployeeApi(
          baseUrl: 'http://api.test/api',
          client: mockClient([], handler),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'shows every employee; only highlighted ones get the green 5+ yrs badge',
    (tester) async {
      await pumpApp(tester, (_) => jsonResponse(sampleResponse));

      expect(find.text('Vikram Rao'), findsOneWidget);
      expect(find.text('Isha Reddy'), findsOneWidget);
      expect(find.text('Ananya Iyer'), findsOneWidget);
      expect(find.text('as of 17 Dec 2026'), findsOneWidget);

      Color cardColor(String id) =>
          tester.widget<Card>(find.byKey(ValueKey('employee-card-$id'))).color!;

      // Every card is white; the highlight lives in the badge, not the background.
      for (final id in ['emp_1', 'emp_2', 'emp_3']) {
        expect(cardColor(id), Colors.white);
      }

      // Exactly one green "5+ yrs" badge, inside the active >5 yrs employee's card.
      final badge = find.byKey(const ValueKey('veteran-badge'));
      expect(badge, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('employee-card-emp_1')),
          matching: badge,
        ),
        findsOneWidget,
      );
      final badgeBox = tester.widget<Container>(
        find.descendant(of: badge, matching: find.byType(Container)).first,
      );
      expect((badgeBox.decoration! as BoxDecoration).color, AppColors.sage);
      expect(
        find.descendant(of: badge, matching: find.text('5+ yrs')),
        findsOneWidget,
      );
    },
  );

  testWidgets('tapping a card opens the detail screen', (tester) async {
    await pumpApp(tester, (_) => jsonResponse(sampleResponse));

    await tester.tap(find.text('Vikram Rao'));
    await tester.pumpAndSettle();

    final header = tester.widget<Container>(
      find.byKey(const ValueKey('detail-header')),
    );
    final gradient =
        (header.decoration! as BoxDecoration).gradient! as LinearGradient;
    expect(gradient.colors, [AppColors.forest, AppColors.sage]);
    expect(find.text('Long-serving team member'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('detail-header')),
        matching: find.byKey(const ValueKey('veteran-badge')),
      ),
      findsOneWidget,
    );
    expect(
      find.text('Active and more than 5 years with the organization'),
      findsOneWidget,
    );
    expect(
      find.text('15 Jan 2020'),
      findsOneWidget,
    ); // joining date, display format
  });

  testWidgets('shows an error state with retry', (tester) async {
    var calls = 0;
    await pumpApp(tester, (_) {
      calls++;
      return calls == 1
          ? jsonResponse({
              'message': 'Employee data source is unavailable.',
            }, 503)
          : jsonResponse(sampleResponse);
    });

    expect(find.text('Could not load employees'), findsOneWidget);
    expect(find.text('Employee data source is unavailable.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Vikram Rao'), findsOneWidget);
  });

  testWidgets(
    'search and chips filter on the device, with no extra API calls',
    (tester) async {
      var calls = 0;
      await pumpApp(tester, (_) {
        calls++;
        return jsonResponse(sampleResponse);
      });
      expect(calls, 1);

      await tester.enterText(
        find.byKey(const ValueKey('search-field')),
        'isha',
      );
      await tester.pump();
      expect(find.text('Isha Reddy'), findsOneWidget);
      expect(find.text('Vikram Rao'), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('search-field')), '');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Inactive'));
      await tester.pump();
      expect(find.text('Ananya Iyer'), findsOneWidget);
      expect(find.text('Isha Reddy'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, '5+ yrs'));
      await tester.pump();
      expect(find.text('Vikram Rao'), findsOneWidget);
      expect(find.text('Ananya Iyer'), findsNothing);

      // Summary counts describe the whole list, not the filtered view.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('stat-total')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      // Chip counts follow the search, not the selected filter.
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('chip-count-all'))).data,
        '3',
      );
      expect(calls, 1, reason: 'filtering must not call the API again');
    },
  );

  testWidgets('shows skeleton cards while the first load is in flight', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      EmployeeApp(
        api: EmployeeApi(
          baseUrl: 'http://api.test/api',
          client: mockClient([], (_) => jsonResponse(sampleResponse)),
        ),
      ),
    );
    // First frame: request not answered yet.
    expect(find.byType(SkeletonCard), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pumpAndSettle();
    expect(find.byType(SkeletonCard), findsNothing);
    expect(find.text('Vikram Rao'), findsOneWidget);
    expect(find.text('Showing all 3'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Inactive'));
    await tester.pump();
    expect(find.text('Showing 1 of 3'), findsOneWidget);
  });

  testWidgets('a slow first load explains the server is waking up', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      EmployeeApp(
        api: EmployeeApi(
          baseUrl: 'http://api.test/api',
          client: MockClient((_) async {
            await Future<void>.delayed(const Duration(seconds: 10));
            return jsonResponse(sampleResponse);
          }),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('waking-up-banner')), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('waking-up-banner')), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('waking-up-banner')), findsNothing);
    expect(find.text('Vikram Rao'), findsOneWidget);
  });

  testWidgets('shows an empty state', (tester) async {
    await pumpApp(
      tester,
      (_) => jsonResponse({
        'data': [],
        'meta': {
          'total': 0,
          'highlighted': 0,
          'active': 0,
          'as_of': '2026-12-17',
        },
      }),
    );

    expect(find.text('No employees found'), findsOneWidget);
  });
}
