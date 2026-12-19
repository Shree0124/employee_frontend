import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/employee_list_screen.dart';
import 'services/employee_api.dart';
import 'theme/app_theme.dart';

/// Status bar over the green headers: transparent background, light icons.
const kLightStatusBar = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light, // Android
  statusBarBrightness: Brightness.dark, // iOS
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status/navigation bars so the header gradient reaches
  // the top of the screen instead of leaving a grey strip (Android).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(kLightStatusBar);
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
