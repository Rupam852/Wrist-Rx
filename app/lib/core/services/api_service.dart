import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  static const Duration _requestTimeout = Duration(seconds: 45);

  /// Lightweight wake-up ping for Render free-tier cold starts.
  Future<void> warmUp() async {
    try {
      await http
          .get(Uri.parse('${ApiConstants.baseUrl}/health'))
          .timeout(const Duration(seconds: 20));
    } catch (_) {}
  }

  Future<Map<String, String>> _getHeaders() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Not authenticated');
    final token = await user.getIdToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> _sendWithColdStartRetry(
    Future<http.Response> Function() requestFn,
  ) async {
    http.Response response;
    try {
      response = await requestFn().timeout(_requestTimeout);
      if (response.statusCode == 502 ||
          response.statusCode == 503 ||
          response.statusCode == 504) {
        await Future.delayed(const Duration(seconds: 3));
        response = await requestFn().timeout(_requestTimeout);
      }
    } on TimeoutException {
      response = await requestFn().timeout(_requestTimeout);
    }
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> get(String path) async {
    final headers = await _getHeaders();
    final uri = Uri.parse('${ApiConstants.baseUrl}$path');
    return _sendWithColdStartRetry(() => http.get(uri, headers: headers));
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    final headers = await _getHeaders();
    final uri = Uri.parse('${ApiConstants.baseUrl}$path');
    final encoded = jsonEncode(body);
    return _sendWithColdStartRetry(
      () => http.post(uri, headers: headers, body: encoded),
    );
  }

  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) async {
    final headers = await _getHeaders();
    final uri = Uri.parse('${ApiConstants.baseUrl}$path');
    final encoded = jsonEncode(body);
    return _sendWithColdStartRetry(
      () => http.put(uri, headers: headers, body: encoded),
    );
  }

  Future<Map<String, dynamic>> delete(String path) async {
    final headers = await _getHeaders();
    final uri = Uri.parse('${ApiConstants.baseUrl}$path');
    return _sendWithColdStartRetry(() => http.delete(uri, headers: headers));
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Server waking up or invalid response (HTTP ${response.statusCode})');
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }
    throw Exception(data['message'] ?? 'API error ${response.statusCode}');
  }
}
