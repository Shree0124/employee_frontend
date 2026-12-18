import 'package:employee_management/main.dart';
import 'package:employee_management/models/employee.dart';
import 'package:employee_management/screens/add_employee_screen.dart';
import 'package:employee_management/screens/employee_detail_screen.dart';
import 'package:employee_management/services/employee_api.dart';
import 'package:employee_management/theme/app_theme.dart';
import 'package:employee_management/widgets/employee_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

/// SPEC.md §6.5: layouts adapt to phone, tablet and desktop widths without overflow.
void main() {
  EmployeeApi api() => EmployeeApi(
    baseUrl: 'http://api.test/api',
    client: mockClient([], (_) => jsonResponse(sampleResponse)),
  );

  void setSize(WidgetTester tester, double width, [double height = 1000]) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: screen));
    await tester.pumpAndSettle();
  }

  /// Number of distinct rows the three sample cards occupy.
  int rowsUsed(WidgetTester tester) => {
    for (final id in ['emp_1', 'emp_2', 'emp_3'])
      tester.getTopLeft(find.byKey(ValueKey('employee-card-$id'))).dy.round(),
  }.length;

  for (final (width, columns) in [(390.0, 1), (800.0, 2), (1400.0, 3)]) {
    testWidgets('list shows $columns card(s) per row at ${width.toInt()}px', (
      tester,
    ) async {
      setSize(tester, width, 1200);
      await tester.pumpWidget(EmployeeApp(api: api()));
      await tester.pumpAndSettle();

      // 3 employees: 1 col -> 3 rows, 2 cols -> 2 rows, 3 cols -> 1 row.
      expect(rowsUsed(tester), (3 / columns).ceil());
    });
  }

  testWidgets('desktop puts search and filter chips on one row', (
    tester,
  ) async {
    setSize(tester, 1400);
    await tester.pumpWidget(EmployeeApp(api: api()));
    await tester.pumpAndSettle();

    final searchY = tester
        .getCenter(find.byKey(const ValueKey('search-field')))
        .dy;
    final chipY = tester.getCenter(find.widgetWithText(ChoiceChip, 'All')).dy;
    expect((searchY - chipY).abs(), lessThan(4));
  });

  final employee = Employee.fromJson(
    employeeJson('emp_1', 'Vikram Rao', highlighted: true, years: 14),
  );

  testWidgets('wide detail: both columns start at the same height', (
    tester,
  ) async {
    setSize(tester, 1440, 1200);
    await pumpScreen(
      tester,
      EmployeeDetailScreen(employee: employee, api: api()),
    );

    double cardTop(String text) => tester
        .getTopLeft(
          find
              .ancestor(of: find.text(text), matching: find.byType(ShadowCard))
              .first,
        )
        .dy;
    double labelTop(String text) => tester.getTopLeft(find.text(text)).dy;

    expect(labelTop('OVERVIEW'), labelTop('CONTACT'));
    expect(cardTop('Long-serving team member'), cardTop('Email'));
  });

  testWidgets('phone detail has no Overview label', (tester) async {
    setSize(tester, 390, 900);
    await pumpScreen(
      tester,
      EmployeeDetailScreen(employee: employee, api: api()),
    );
    expect(find.text('OVERVIEW'), findsNothing);
  });

  for (final width in [390.0, 1440.0]) {
    testWidgets(
      'add form: every field in one card, one column at ${width.toInt()}px',
      (tester) async {
        setSize(tester, width, 1000);
        await pumpScreen(tester, AddEmployeeScreen(api: api()));

        final card = find.byKey(const ValueKey('add-form-card'));
        const fields = [
          'field-name',
          'field-email',
          'field-designation',
          'field-department',
          'field-joining-date',
          'field-active',
        ];
        final lefts = <double>{};
        var previousTop = -1.0;
        for (final key in fields) {
          final f = find.byKey(ValueKey(key));
          expect(
            find.descendant(of: card, matching: f),
            findsOneWidget,
            reason: '$key in the card',
          );
          final rect = tester.getRect(f);
          expect(
            rect.top,
            greaterThan(previousTop),
            reason: '$key below the previous field',
          );
          previousTop = rect.top;
          if (key != 'field-active') lefts.add(rect.left.roundToDouble());
        }
        expect(lefts, hasLength(1), reason: 'all inputs share one column');
        expect(
          find.descendant(
            of: card,
            matching: find.byKey(const ValueKey('add-intro')),
          ),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('wide add form: Save sits right under the card, same width', (
    tester,
  ) async {
    setSize(tester, 1440, 1000);
    await pumpScreen(tester, AddEmployeeScreen(api: api()));

    final cardRect = tester.getRect(
      find.byKey(const ValueKey('add-form-card')),
    );
    final saveRect = tester.getRect(
      find.byKey(const ValueKey('save-employee')),
    );
    expect(saveRect.top - cardRect.bottom, inInclusiveRange(12, 32));
    expect(saveRect.width, cardRect.width);
    expect(cardRect.width, lessThanOrEqualTo(640));
  });

  testWidgets('phone add form: Save is pinned to the bottom', (tester) async {
    setSize(tester, 390, 844);
    await pumpScreen(tester, AddEmployeeScreen(api: api()));

    final saveBottom = tester
        .getBottomLeft(find.byKey(const ValueKey('save-employee')))
        .dy;
    expect(844 - saveBottom, lessThanOrEqualTo(24));
  });

  /// Pushes [screen] on top of a placeholder list so going back can be checked.
  Future<void> pushOverList(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => screen)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  for (final width in [390.0, 820.0]) {
    testWidgets('phone/tablet (${width.toInt()}px) keep the back arrow', (
      tester,
    ) async {
      setSize(tester, width);
      await pushOverList(
        tester,
        EmployeeDetailScreen(employee: employee, api: api()),
      );
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.byKey(const ValueKey('breadcrumb')), findsNothing);
    });
  }

  testWidgets('desktop detail: no back arrow; breadcrumb and Esc go back', (
    tester,
  ) async {
    setSize(tester, 1440);
    await pushOverList(
      tester,
      EmployeeDetailScreen(employee: employee, api: api()),
    );
    expect(find.byType(BackButton), findsNothing);
    expect(find.byKey(const ValueKey('breadcrumb')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('breadcrumb-employees')));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget); // back on the list

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('desktop add screen: breadcrumb instead of back arrow', (
    tester,
  ) async {
    setSize(tester, 1440);
    await pushOverList(tester, AddEmployeeScreen(api: api()));
    expect(find.byType(BackButton), findsNothing);
    await tester.tap(find.byKey(const ValueKey('breadcrumb-employees')));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('desktop detail uses a compact horizontal header', (
    tester,
  ) async {
    Rect header() =>
        tester.getRect(find.byKey(const ValueKey('detail-header')));
    Rect avatar() => tester.getRect(find.byType(EmployeeAvatar).first);
    Rect name() => tester.getRect(find.text(employee.name).first);

    setSize(tester, 1440);
    await pumpScreen(
      tester,
      EmployeeDetailScreen(employee: employee, api: api()),
    );
    final wideHeight = header().height;
    // Avatar sits to the left of the name, on the same line.
    expect(avatar().right, lessThan(name().left));
    expect((avatar().center.dy - name().center.dy).abs(), lessThan(60));

    setSize(tester, 390);
    await pumpScreen(
      tester,
      EmployeeDetailScreen(employee: employee, api: api()),
    );
    // Phone: stacked, centred layout with the taller header.
    expect(avatar().bottom, lessThan(name().top));
    expect(header().height, greaterThan(wideHeight));
  });

  for (final width in [
    320.0,
    390.0,
    600.0,
    899.0,
    900.0,
    1024.0,
    1440.0,
    1920.0,
  ]) {
    testWidgets('no overflow on any screen at ${width.toInt()}px', (
      tester,
    ) async {
      setSize(tester, width, 900);

      await tester.pumpWidget(EmployeeApp(api: api()));
      await tester.pumpAndSettle();

      await pumpScreen(
        tester,
        EmployeeDetailScreen(employee: employee, api: api()),
      );
      expect(
        find.byKey(const ValueKey('detail-two-pane')),
        width >= 900 ? findsOneWidget : findsNothing,
      );

      await pumpScreen(
        tester,
        AddEmployeeScreen(
          api: api(),
          departments: const ['Engineering', 'Finance'],
        ),
      );
      expect(find.byKey(const ValueKey('add-form-card')), findsOneWidget);
      expect(find.byKey(const ValueKey('add-two-pane')), findsNothing);

      expect(tester.takeException(), isNull);
    });
  }
}
