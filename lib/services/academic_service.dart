import 'dart:convert';
import 'package:http/http.dart' as http;

typedef JsonMap = Map<String, dynamic>;
typedef JsonMapList = List<JsonMap>;

class AcademicService {
  static const String baseUrl = 'https://eleesa-backend.onrender.com/api';

  Future<JsonMap> fetchOverview({
    required String email,
    required String level,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/academic/overview?email=${Uri.encodeComponent(email)}&level=${Uri.encodeComponent(level)}',
    );
    final res = await http.get(uri).timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as JsonMap;
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    throw Exception(data['message'] ?? 'Failed to load academic overview');
  }

  Future<JsonMapList> fetchCourses() async {
    final res = await http
        .get(Uri.parse('$baseUrl/academic/courses'))
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as JsonMap;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final raw = data['courses'];
      final list = <JsonMap>[];
      if (raw is Iterable) {
        for (final item in raw) {
          if (item is Map) list.add(JsonMap.from(item));
        }
      }
      return list;
    }
    throw Exception(data['message'] ?? 'Failed to load courses');
  }

  Future<String> saveCourse(JsonMap payload) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/academic/courses'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as JsonMap;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return (data['message'] ?? 'Course saved.').toString();
    }
    throw Exception(data['message'] ?? 'Failed to save course');
  }

  Future<JsonMap> fetchTimetableAndCalendar() async {
    final res = await http
        .get(Uri.parse('$baseUrl/academic/timetable'))
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as JsonMap;
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    throw Exception(data['message'] ?? 'Failed to load timetable');
  }

  Future<String> addTimetableSlot(JsonMap payload) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/academic/timetable'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as JsonMap;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return (data['message'] ?? 'Timetable updated.').toString();
    }
    throw Exception(data['message'] ?? 'Failed to add timetable slot');
  }

  Future<String> addCalendarEvent(JsonMap payload) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/academic/calendar'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as JsonMap;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return (data['message'] ?? 'Calendar updated.').toString();
    }
    throw Exception(data['message'] ?? 'Failed to add calendar milestone');
  }

  Future<String> updateDepartmentInfo(JsonMap payload) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/academic/department-info'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as JsonMap;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return (data['message'] ?? 'Department info updated.').toString();
    }
    throw Exception(data['message'] ?? 'Failed to update department info');
  }

  Future<String> updateStaffProfile(JsonMap payload) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/academic/staff-update'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as JsonMap;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return (data['message'] ?? 'Faculty card updated.').toString();
    }
    throw Exception(data['message'] ?? 'Failed to update faculty profile');
  }
  Future<void> deleteCourse({
    required int id,
    required String requesterEmail,
  }) async {
    final res = await http.delete(
      Uri.parse('$baseUrl/api/academic/courses/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'requester_email': requesterEmail}),
    );
    if (res.statusCode >= 400) {
      throw Exception('Failed to delete course (${res.statusCode})');
    }
  }

  Future<void> updateTimetableSlot({
    required int id,
    required Map<String, dynamic> payload,
  }) async {
    final res = await http.put(
      Uri.parse('$baseUrl/api/academic/timetables/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    if (res.statusCode >= 400) {
      throw Exception('Failed to update timetable slot (${res.statusCode})');
    }
  }

  Future<void> deleteTimetableSlot({
    required int id,
    required String requesterEmail,
  }) async {
    final res = await http.delete(
      Uri.parse('$baseUrl/api/academic/timetables/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'requester_email': requesterEmail}),
    );
    if (res.statusCode >= 400) {
      throw Exception('Failed to delete timetable slot (${res.statusCode})');
    }
  }

  Future<void> updateCalendarEvent({
    required int id,
    required Map<String, dynamic> payload,
  }) async {
    final res = await http.put(
      Uri.parse('$baseUrl/api/academic/calendar/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    if (res.statusCode >= 400) {
      throw Exception('Failed to update calendar event (${res.statusCode})');
    }
  }

  Future<void> deleteCalendarEvent({
    required int id,
    required String requesterEmail,
  }) async {
    final res = await http.delete(
      Uri.parse('$baseUrl/api/academic/calendar/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'requester_email': requesterEmail}),
    );
    if (res.statusCode >= 400) {
      throw Exception('Failed to delete calendar event (${res.statusCode})');
    }
  }
}