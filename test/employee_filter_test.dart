import 'package:employee_management/models/employee.dart';
import 'package:employee_management/utils/employee_filter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

/// SPEC.md §6.2: client-side search and filter chips.
void main() {
  final employees = EmployeeList.fromJson(sampleResponse).employees;
  // Vikram Rao: active, highlighted · Isha Reddy: active · Ananya Iyer: inactive
  List<String> names(List<Employee> list) => list.map((e) => e.name).toList();

  test('All keeps everything in API order', () {
    expect(names(filterEmployees(employees)), [
      'Vikram Rao',
      'Isha Reddy',
      'Ananya Iyer',
    ]);
  });

  test('chips filter by highlight and status', () {
    expect(
      names(filterEmployees(employees, filter: EmployeeFilter.highlighted)),
      ['Vikram Rao'],
    );
    expect(names(filterEmployees(employees, filter: EmployeeFilter.active)), [
      'Vikram Rao',
      'Isha Reddy',
    ]);
    expect(names(filterEmployees(employees, filter: EmployeeFilter.inactive)), [
      'Ananya Iyer',
    ]);
  });

  test('search is case-insensitive, trimmed and matches any text field', () {
    expect(names(filterEmployees(employees, search: '  REDDY ')), [
      'Isha Reddy',
    ]);
    expect(names(filterEmployees(employees, search: 'emp_3@zylu')), [
      'Ananya Iyer',
    ]); // email
    expect(
      filterEmployees(employees, search: 'engineering'),
      hasLength(3),
    ); // department
    expect(filterEmployees(employees, search: 'nobody'), isEmpty);
  });

  test('search and chip combine', () {
    expect(
      filterEmployees(
        employees,
        search: 'reddy',
        filter: EmployeeFilter.inactive,
      ),
      isEmpty,
    );
    expect(
      names(
        filterEmployees(
          employees,
          search: 'a',
          filter: EmployeeFilter.inactive,
        ),
      ),
      ['Ananya Iyer'],
    );
  });
}
