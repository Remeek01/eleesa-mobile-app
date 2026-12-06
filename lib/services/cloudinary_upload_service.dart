import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class CloudinaryUploadService {
  static const String _cloudName = 'ch32degy';
  static const String _uploadPreset = 'eleesa_unsigned';

  static Uri get _uploadUri =>
      Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload');

  /// Uploads raw image bytes (works on Android, iOS, and Web) and returns the HTTPS URL.
  static Future<String> uploadBytes(
    Uint8List bytes, {
    String filename = 'eleesa_upload.jpg',
    String folder = 'eleesa_uploads',
  }) async {
    final request = http.MultipartRequest('POST', _uploadUri)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = folder
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
        ),
      );

    final streamed = await request.send().timeout(const Duration(seconds: 30));
    final responseBody = await streamed.stream.bytesToString();
    final data = jsonDecode(responseBody) as Map<String, dynamic>;

    if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
      final secureUrl = data['secure_url']?.toString();
      if (secureUrl != null && secureUrl.isNotEmpty) {
        return secureUrl;
      }
      throw Exception('Cloudinary did not return a secure_url.');
    }

    final errorMsg = (data['error'] as Map<String, dynamic>?)?['message'] ??
        'Image upload failed (${streamed.statusCode})';
    throw Exception(errorMsg);
  }

  /// Convenience helper for local file paths on mobile.
  static Future<String> uploadFile(
    String filePath, {
    String folder = 'eleesa_uploads',
  }) async {
    final request = http.MultipartRequest('POST', _uploadUri)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = folder
      ..files.add(await http.MultipartFile.fromPath('file', filePath));

    final streamed = await request.send().timeout(const Duration(seconds: 30));
    final responseBody = await streamed.stream.bytesToString();
    final data = jsonDecode(responseBody) as Map<String, dynamic>;

    if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
      final secureUrl = data['secure_url']?.toString();
      if (secureUrl != null && secureUrl.isNotEmpty) {
        return secureUrl;
      }
      throw Exception('Cloudinary did not return a secure_url.');
    }

    final errorMsg = (data['error'] as Map<String, dynamic>?)?['message'] ??
        'Image upload failed (${streamed.statusCode})';
    throw Exception(errorMsg);
  }
}