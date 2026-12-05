import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/announcement.dart';

class ApiService {
  static const String baseUrl = 'https://eleesa-backend.onrender.com';

  Future<List<Announcement>> fetchNotices({String? userEmail}) async {
    final uri = Uri.parse('$baseUrl/api/wave4/notices').replace(
      queryParameters: (userEmail != null && userEmail.trim().isNotEmpty)
          ? {'user_email': userEmail.trim()}
          : null,
    );
    final res = await http.get(
      uri,
      headers: {'Content-Type': 'application/json'},
    );
    final data = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300 && data['ok'] == true) {
      final list = (data['notices'] as List<dynamic>? ?? []);
      return list
          .map((e) => Announcement.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    throw Exception(data['message'] ?? 'Failed to load notices.');
  }

  Future<Announcement> createNotice({
    required String title,
    required String content,
    required String category,
    required String authorName,
    required String authorRole,
    String? authorEmail,
    String? eventDate,
    String targetAudience = 'all_users',
    String? imageUrl,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/wave4/notices'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'title': title.trim(),
        'content': content.trim(),
        'category': category.trim(),
        'author_name': authorName.trim(),
        'author_role': authorRole.trim(),
        'author_email': authorEmail?.trim(),
        'event_date': eventDate?.trim(),
        'target_audience': targetAudience,
        'image_url': imageUrl,
      }),
    );
    final data = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300 && data['ok'] == true) {
      return Announcement.fromJson(Map<String, dynamic>.from(data['notice']));
    }
    throw Exception(data['message'] ?? 'Failed to publish notice.');
  }

  Future<Announcement> updateNotice({
    required int noticeId,
    required String title,
    required String content,
    required String category,
    required String userEmail,
    required String userRole,
    String? eventDate,
    String? imageUrl,
  }) async {
    final res = await http.put(
      Uri.parse('$baseUrl/api/wave4/notices/$noticeId'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'title': title.trim(),
        'content': content.trim(),
        'category': category.trim(),
        'event_date': eventDate?.trim(),
        'image_url': imageUrl,
        'user_email': userEmail.trim(),
        'user_role': userRole.trim(),
      }),
    );
    final data = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300 && data['ok'] == true) {
      return Announcement.fromJson(Map<String, dynamic>.from(data['notice']));
    }
    throw Exception(data['message'] ?? 'Failed to update notice.');
  }

  Future<void> deleteNotice({
    required int noticeId,
    required String userEmail,
    required String userRole,
  }) async {
    final res = await http.delete(
      Uri.parse('$baseUrl/api/wave4/notices/$noticeId'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'user_email': userEmail.trim(),
        'user_role': userRole.trim(),
      }),
    );
    final data = jsonDecode(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300 || data['ok'] != true) {
      throw Exception(data['message'] ?? 'Failed to delete notice.');
    }
  }

  Future<Map<String, dynamic>> toggleNoticeRsvp({
    required int noticeId,
    required String userEmail,
    required String userName,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/wave4/notices/$noticeId/rsvp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'user_email': userEmail.trim(),
        'user_name': userName.trim(),
      }),
    );
    final data = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300 && data['ok'] == true) {
      return Map<String, dynamic>.from(data);
    }
    throw Exception(data['message'] ?? 'Failed to update RSVP.');
     }
  }