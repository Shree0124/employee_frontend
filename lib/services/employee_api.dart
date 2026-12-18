import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/employee.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// HTTP 422 from the API: [fieldErrors] maps a field (e.g. `email`) to its first message.
class ApiValidationException extends ApiException {
  ApiValidationException(super.message, this.fieldErrors);
  final Map<String, String> fieldErrors;
}

/// HTTP client for the Laravel API. Pass a custom [http.Client] in tests.
class EmployeeApi {
  EmployeeApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  // Long enough for a free Render instance to wake up (~50s) on first request.
  static const _timeout = Duration(seconds: 60);
  static const _headers = {'Accept': 'application/json'};

  /// Fetches the whole list once; search and filters are applied on the
  /// device (see utils/employee_filter.dart).
  Future<EmployeeList> fetchEmployees() async => EmployeeList.fromJson(
    await _send(
      () => _client.get(Uri.parse('$_baseUrl/employees'), headers: _headers),
    ),
  );

  Future<Employee> fetchEmployee(String id) async {
    final uri = Uri.parse('$_baseUrl/employees/${Uri.encodeComponent(id)}');
    final json = await _send(() => _client.get(uri, headers: _headers));
    return Employee.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// POST /employees. Throws [ApiValidationException] on 422.
  Future<Employee> createEmployee(EmployeeDraft draft) async {
    final json = await _send(
      () => _client.post(
        Uri.parse('$_baseUrl/employees'),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(draft.toJson()),
      ),
    );
    return Employee.fromJson(json['data'] as Map<String, dynamic>);
  }

  /// PATCH /employees/{id}: change activity status. Returns the updated
  /// employee with `is_highlighted` recomputed by the backend.
  Future<Employee> updateStatus(String id, {required bool isActive}) async {
    final json = await _send(
      () => _client.patch(
        Uri.parse('$_baseUrl/employees/${Uri.encodeComponent(id)}'),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode({'is_active': isActive}),
      ),
    );
    return Employee.fromJson(json['data'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request,
  ) async {
    final http.Response res;
    try {
      res = await request().timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The server took too long to respond.');
    } catch (_) {
      throw ApiException('Cannot reach the server at $_baseUrl.');
    }

    Map<String, dynamic>? body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      body = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300 && body != null) {
      return body;
    }

    final message =
        (body?['message'] as String?) ??
        'Unexpected error (HTTP ${res.statusCode}).';
    if (res.statusCode == 422 && body?['errors'] is Map) {
      final errors = <String, String>{};
      (body!['errors'] as Map).forEach((field, messages) {
        if (messages is List && messages.isNotEmpty) {
          errors['$field'] = '${messages.first}';
        }
      });
      throw ApiValidationException(message, errors);
    }
    throw ApiException(message);
  }
}
