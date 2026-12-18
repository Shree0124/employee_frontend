import 'package:flutter/material.dart';

import 'screens/employee_list_screen.dart';
import 'services/employee_api.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(EmployeeApp(api: EmployeeApi()));
}

class EmployeeApp extends StatelessWidget {
  const EmployeeApp({super.key, required this.api});

  final EmployeeApi api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Employee Management',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: EmployeeListScreen(api: api),
    );
  }
}
