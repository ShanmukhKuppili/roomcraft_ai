import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'constants.dart';

/// Centralized API service with timeout and structured error handling.
///
/// All network calls in the app MUST go through this service.
class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  // ── GET ───────────────────────────────────────────────────
  Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, String>? headers,
    Map<String, String>? queryParams,
  }) async {
    var uri = Uri.parse('${AppConstants.baseUrl}$endpoint');
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }
    try {
      final response = await _client
          .get(uri, headers: _mergeHeaders(headers))
          .timeout(AppConstants.apiTimeout);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException('Request timed out. Please try again.');
    } on http.ClientException catch (e) {
      throw ApiException('Network error: ${e.message}');
    } catch (e) {
      throw ApiException('Unexpected error: $e');
    }
  }

  // ── POST ──────────────────────────────────────────────────
  Future<Map<String, dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    final uri = Uri.parse('${AppConstants.baseUrl}$endpoint');
    try {
      final response = await _client
          .post(
            uri,
            headers: _mergeHeaders(headers),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(timeout ?? AppConstants.apiTimeout);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException('Request timed out. Please try again.');
    } on http.ClientException catch (e) {
      throw ApiException('Network error: ${e.message}');
    } catch (e) {
      throw ApiException('Unexpected error: $e');
    }
  }

  // ── POST Multipart (for image uploads) ────────────────────
  Future<Map<String, dynamic>> postMultipart(
    String endpoint, {
    required String filePath,
    String fileField = 'file',
    Map<String, String>? fields,
    Duration? timeout,
  }) async {
    final uri = Uri.parse('${AppConstants.baseUrl}$endpoint');
    try {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll(_mergeHeaders(null))
        ..files.add(await http.MultipartFile.fromPath(fileField, filePath));

      if (fields != null) {
        request.fields.addAll(fields);
      }

      final streamed = await request.send().timeout(
        timeout ?? AppConstants.apiTimeout,
      );
      final response = await http.Response.fromStream(streamed);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException('Upload timed out. Please try again.');
    } on http.ClientException catch (e) {
      throw ApiException('Network error: ${e.message}');
    } catch (e) {
      throw ApiException('Unexpected error: $e');
    }
  }

  // ── Helpers ───────────────────────────────────────────────
  Map<String, String> _mergeHeaders(Map<String, String>? extra) {
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (extra != null) ...extra,
    };
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return {'data': decoded};
      } on FormatException {
        throw ApiException('Invalid response format from server.');
      }
    } else {
      String message;
      try {
        final errorBody = jsonDecode(response.body);
        message = errorBody['message'] ?? errorBody['error'] ?? 'Unknown error';
      } catch (_) {
        message = 'Server error (${response.statusCode})';
      }
      throw ApiException(message, statusCode: response.statusCode);
    }
  }

  /// Dispose the HTTP client when no longer needed.
  void dispose() {
    _client.close();
  }
}

/// Custom exception for API errors.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException($statusCode): $message';
}
