import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> employeeJson(
  String id,
  String name, {
  bool active = true,
  bool highlighted = false,
  int years = 2,
}) => {
  'id': id,
  'name': name,
  'email': '$id@zylu.test',
  'designation': 'Engineer',
  'department': 'Engineering',
  'joining_date': '2020-01-15',
  'is_active': active,
  'years_of_service': years,
  'is_highlighted': highlighted,
};

final sampleResponse = {
  'data': [
    employeeJson('emp_1', 'Vikram Rao', highlighted: true, years: 14),
    employeeJson('emp_2', 'Isha Reddy', years: 4),
    employeeJson('emp_3', 'Ananya Iyer', active: false, years: 12),
  ],
  'meta': {'total': 3, 'highlighted': 1, 'active': 2, 'as_of': '2026-12-17'},
};

/// Records the requests it receives and answers with [handler].
MockClient mockClient(
  List<http.Request> log,
  http.Response Function(http.Request) handler,
) => MockClient((req) async {
  log.add(req);
  return handler(req);
});

http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);
