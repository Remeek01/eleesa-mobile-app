import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/announcement.dart';

class ApiService {
  static const String baseUrl = 'https://eleesa-backend.onrender.com/api';

  final Map<String, String> _headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Uri _buildUri(String endpoint, [Map<String, String>? queryParams]) {
    final uri = Uri.parse('$baseUrl$endpoint');
    if (queryParams != null && queryParams.isNotEmpty) {
      return uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  Future<dynamic> _sendWithWakeupFeedback({
    required Future<http.Response> Function() requestFn,
    void Function(String status)? onStatusChange,
  }) async {
    Timer? wakeupTimer;
    Timer? slowWakeupTimer;

    if (onStatusChange != null) {
      wakeupTimer = Timer(const Duration(seconds: 3), () {
        onStatusChange('Waking up ELEESA server...');
      });
      slowWakeupTimer = Timer(const Duration(seconds: 12), () {
        onStatusChange('Energizing Render instance & database link...');
      });
    }

    try {
      final response = await requestFn().timeout(const Duration(seconds: 60));
      return _handleResponse(response);
    } on TimeoutException {
      throw Exception('Server took too long to wake up. Please tap again.');
    } finally {
      wakeupTimer?.cancel();
      slowWakeupTimer?.cancel();
    }
  }

  Future<dynamic> get(
    String endpoint, {
    Map<String, String>? queryParams,
    void Function(String status)? onStatusChange,
  }) {
    final uri = _buildUri(endpoint, queryParams);
    return _sendWithWakeupFeedback(
      requestFn: () => http.get(uri, headers: _headers),
      onStatusChange: onStatusChange,
    );
  }

  Future<dynamic> post(
    String endpoint,
    Map<String, dynamic> body, {
    void Function(String status)? onStatusChange,
  }) {
    final uri = _buildUri(endpoint);
    return _sendWithWakeupFeedback(
      requestFn: () =>
          http.post(uri, headers: _headers, body: jsonEncode(body)),
      onStatusChange: onStatusChange,
    );
  }

  Future<dynamic> put(
    String endpoint,
    Map<String, dynamic> body, {
    void Function(String status)? onStatusChange,
  }) {
    final uri = _buildUri(endpoint);
    return _sendWithWakeupFeedback(
      requestFn: () =>
          http.put(uri, headers: _headers, body: jsonEncode(body)),
      onStatusChange: onStatusChange,
    );
  }

  Future<dynamic> delete(
    String endpoint, {
    Map<String, String>? queryParams,
    void Function(String status)? onStatusChange,
  }) {
    final uri = _buildUri(endpoint, queryParams);
    return _sendWithWakeupFeedback(
      requestFn: () => http.delete(uri, headers: _headers),
      onStatusChange: onStatusChange,
    );
  }

  dynamic _handleResponse(http.Response response) {
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return response.body;
        }
        throw Exception('Server error (${response.statusCode}). Please try again.');
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    if (decoded is Map<String, dynamic>) {
      throw Exception(
        decoded['message'] ??
            decoded['detail'] ??
            'Request failed (${response.statusCode})',
      );
    }
    throw Exception('Request failed (${response.statusCode})');
  }

  Future<List<Announcement>> fetchAnnouncements({
    void Function(String status)? onStatusChange,
  }) async {
    final data = await get('/wave4/notices', onStatusChange: onStatusChange);

    final List<dynamic> items =
        (data is Map<String, dynamic> && data['notices'] is List)
            ? data['notices'] as List<dynamic>
            : (data is List ? data : []);

    return items
        .map((item) => Announcement.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}