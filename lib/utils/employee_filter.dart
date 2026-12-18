import '../models/employee.dart';

/// Filter chips on the list screen (SPEC.md §6.2).
enum EmployeeFilter { all, highlighted, active, inactive }

/// Client-side filtering: the list is fetched once and filtered in memory,
/// so search and chips respond instantly without extra API calls.
///
/// [search] matches name, email, designation or department, ignoring case.
/// The order of [employees] (highlighted first, then by name, from the API) is kept.
List<Employee> filterEmployees(
  List<Employee> employees, {
  String search = '',
  EmployeeFilter filter = EmployeeFilter.all,
}) {
  final query = search.trim().toLowerCase();

  return employees.where((e) {
    final matchesFilter = switch (filter) {
      EmployeeFilter.all => true,
      EmployeeFilter.highlighted => e.isHighlighted,
      EmployeeFilter.active => e.isActive,
      EmployeeFilter.inactive => !e.isActive,
    };
    if (!matchesFilter) return false;
    if (query.isEmpty) return true;

    return [
      e.name,
      e.email,
      e.designation,
      e.department,
    ].any((field) => field.toLowerCase().contains(query));
  }).toList();
}
