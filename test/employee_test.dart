import 'package:employee_management/models/employee.dart';
import 'package:employee_management/services/employee_api.dart';
import 'package:employee_management/utils/date_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures.dart';

/// SPEC.md §7 AC9
void main() {
  test('parses the list contract', () {
    final list = EmployeeList.fromJson(sampleResponse);

    expect(list.employees, hasLength(3));
    expect(list.meta.total, 3);
    expect(list.meta.highlighted, 1);
    expect(list.meta.asOf, DateTime(2026, 12, 17));

    final vikram = list.employees.first;
    expect(vikram.isHighlighted, isTrue);
    expect(vikram.yearsOfService, 14);
    expect(vikram.joiningDate, DateTime(2020, 1, 15));
    expect(vikram.initials, 'VR');
  });

  test('formats dates as DD Mon YYYY', () {
    expect(formatDisplayDate(DateTime(2026, 12, 17)), '17 Dec 2026');
    expect(formatDisplayDate(DateTime(2020, 3, 9)), '09 Mar 2020');
    expect(formatDisplayDate(DateTime(2015, 1, 1)), '01 Jan 2015');
  });

  test('fetches the whole list once, without query parameters', () async {
    final log = <http.Request>[];
    final api = EmployeeApi(
      baseUrl: 'http://api.test/api',
      client: mockClient(log, (_) => jsonResponse(sampleResponse)),
    );

    await api.fetchEmployees();

    expect(log.single.url.toString(), 'http://api.test/api/employees');
  });

  test('EmployeeDraft serialises dates as YYYY-MM-DD', () {
    final draft = EmployeeDraft(
      name: ' Neha ',
      email: 'n@z.test ',
      designation: 'Analyst',
      department: 'Finance',
      joiningDate: DateTime(2019, 4, 1),
      isActive: false,
    );
    expect(draft.toJson(), {
      'name': 'Neha',
      'email': 'n@z.test',
      'designation': 'Analyst',
      'department': 'Finance',
      'joining_date': '2019-04-01',
      'is_active': false,
    });
  });

  test('surfaces the API error message', () async {
    final api = EmployeeApi(
      baseUrl: 'http://api.test/api',
      client: mockClient(
        [],
        (_) => jsonResponse({
          'message': 'Employee data source is unavailable.',
        }, 503),
      ),
    );

    expect(
      () => api.fetchEmployees(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Employee data source is unavailable.',
        ),
      ),
    );
  });
}
