import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/announcement.dart';

class ApiService {
  static const String baseUrl = 'https://eleesa-backend.onrender.com';

  Future<List<Announcement>> fetchNotices({String? userEmail}) async {
    final uri = Uri.parse('$baseUrl/api/wave4/notices');
    final response = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200) {
      throw Exception('Failed to load notices (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body);
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map && decoded['notices'] is List) {
      rawList = decoded['notices'] as List<dynamic>;
    } else if (decoded is Map && decoded['data'] is List) {
      rawList = decoded['data'] as List<dynamic>;
    } else {
      rawList = <dynamic>[];
    }

    return rawList
        .whereType()
        .map(
          (item) => Announcement.fromJson(
            JsonMap.from(item),
            currentUserEmail: userEmail,
          ),
        )
        .toList();
  }

  Future<Announcement> createNotice({
  required String title,
  required String content,
  required String category,
  required String authorName,
  required String authorRole,
  String? eventDate,
  String targetAudience = 'all_users',
}) async {
  // Inside your jsonEncode({ ... }) payload, include:
  // 'target_audience': targetAudience,
    final uri = Uri.parse('$baseUrl/api/wave4/notices');
    final payload = <String, dynamic>{
      'title': title.trim(),
      'content': content.trim(),
      'body': content.trim(),
      'category': category.trim(),
      'author_name': authorName.trim(),
      'posted_by': authorName.trim(),
      'author_role': authorRole.trim(),
      if (eventDate != null && eventDate.trim().isNotEmpty)
        'event_date': eventDate.trim(),
    };

    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200 && response.statusCode != 201) {
      String msg = 'Failed to publish notice (${response.statusCode})';
      try {
        final err = jsonDecode(response.body);
        if (err is Map && err['message'] != null) {
          msg = err['message'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map) {
      final rawNotice = decoded['notice'] is Map
          ? JsonMap.from(decoded['notice'] as Map)
          : JsonMap.from(decoded);
      return Announcement.fromJson(rawNotice);
    }

    return Announcement(
      id: DateTime.now().millisecondsSinceEpoch,
      title: title.trim(),
      content: content.trim(),
      category: category.trim(),
      authorName: authorName.trim(),
      authorRole: authorRole.trim(),
      eventDate: eventDate?.trim(),
      createdAt: DateTime.now().toIso8601String(),
    );
  }

  Future<JsonMap> toggleNoticeRsvp({
    required int noticeId,
    required String userEmail,
    required String userName,
  }) async {
    final uri = Uri.parse('$baseUrl/api/wave4/notices/$noticeId/rsvp');
    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'email': userEmail.trim(),
            'user_email': userEmail.trim(),
            'full_name': userName.trim(),
          }),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200 && response.statusCode != 201) {
      String msg = 'Could not update RSVP (${response.statusCode})';
      try {
        final err = jsonDecode(response.body);
        if (err is Map && err['message'] != null) {
          msg = err['message'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map) {
      return JsonMap.from(decoded);
    }
    return <String, dynamic>{};
  }
}