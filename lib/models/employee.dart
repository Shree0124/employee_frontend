/// Mirrors the API contract in SPEC.md §5.
class Employee {
  const Employee({
    required this.id,
    required this.name,
    required this.email,
    required this.designation,
    required this.department,
    required this.joiningDate,
    required this.isActive,
    required this.yearsOfService,
    required this.isHighlighted,
  });

  final String id;
  final String name;
  final String email;
  final String designation;
  final String department;
  final DateTime joiningDate;
  final bool isActive;

  /// Computed by the backend.
  final int yearsOfService;

  /// Active AND more than 5 years. Computed by the backend (single source of truth).
  final bool isHighlighted;

  factory Employee.fromJson(Map<String, dynamic> json) => Employee(
    id: json['id'] as String,
    name: json['name'] as String,
    email: json['email'] as String,
    designation: json['designation'] as String,
    department: json['department'] as String,
    joiningDate: DateTime.parse(json['joining_date'] as String),
    isActive: json['is_active'] as bool,
    yearsOfService: (json['years_of_service'] as num).toInt(),
    isHighlighted: json['is_highlighted'] as bool,
  );

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}

class EmployeeMeta {
  const EmployeeMeta({
    required this.total,
    required this.highlighted,
    required this.active,
    required this.asOf,
  });

  final int total;
  final int highlighted;
  final int active;

  /// Date the backend evaluated the highlight rule on.
  final DateTime asOf;

  factory EmployeeMeta.fromJson(Map<String, dynamic> json) => EmployeeMeta(
    total: (json['total'] as num).toInt(),
    highlighted: (json['highlighted'] as num).toInt(),
    active: (json['active'] as num).toInt(),
    asOf: DateTime.parse(json['as_of'] as String),
  );
}

class EmployeeList {
  const EmployeeList({required this.employees, required this.meta});

  final List<Employee> employees;
  final EmployeeMeta meta;

  factory EmployeeList.fromJson(Map<String, dynamic> json) => EmployeeList(
    employees: (json['data'] as List)
        .map((e) => Employee.fromJson(e as Map<String, dynamic>))
        .toList(),
    meta: EmployeeMeta.fromJson(json['meta'] as Map<String, dynamic>),
  );
}

/// Form input for POST /employees (SPEC.md §5). The backend assigns the id and
/// computes years_of_service / is_highlighted.
class EmployeeDraft {
  const EmployeeDraft({
    required this.name,
    required this.email,
    required this.designation,
    required this.department,
    required this.joiningDate,
    required this.isActive,
  });

  final String name;
  final String email;
  final String designation;
  final String department;
  final DateTime joiningDate;
  final bool isActive;

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'email': email.trim(),
    'designation': designation.trim(),
    'department': department.trim(),
    'joining_date':
        '${joiningDate.year.toString().padLeft(4, '0')}-'
        '${joiningDate.month.toString().padLeft(2, '0')}-'
        '${joiningDate.day.toString().padLeft(2, '0')}',
    'is_active': isActive,
  };
}
