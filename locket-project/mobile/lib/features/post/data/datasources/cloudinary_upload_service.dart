import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../core/errors/post_exception.dart';

class CloudinaryUploadResult {
  final String secureUrl;
  final String publicId;
  final int width;
  final int height;

  const CloudinaryUploadResult({
    required this.secureUrl,
    required this.publicId,
    required this.width,
    required this.height,
  });
}

/// Xin chữ ký từ backend rồi upload ảnh thẳng lên Cloudinary.
/// api_secret chỉ nằm ở backend.
class CloudinaryUploadService {
  CloudinaryUploadService({FirebaseAuth? auth, http.Client? client})
    : _auth = auth ?? FirebaseAuth.instance,
      _client = client ?? http.Client();

  final FirebaseAuth _auth;
  final http.Client _client;

  static const _signTimeout = Duration(seconds: 30);
  static const _uploadTimeout = Duration(seconds: 60);

  Future<CloudinaryUploadResult> uploadPostImage(File image) async {
    final signed = await _fetchSignature();

    final params = Map<String, dynamic>.from(signed['params'] as Map);
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/${signed['cloudName']}/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['api_key'] = signed['apiKey'] as String
      ..fields['signature'] = signed['signature'] as String
      // Phải gửi ĐÚNG các giá trị đã được ký (folder, timestamp, ...)
      ..fields.addAll(params.map((k, v) => MapEntry(k, v.toString())))
      ..files.add(await http.MultipartFile.fromPath('file', image.path));

    final streamed = await _client.send(request).timeout(_uploadTimeout);
    final response = await http.Response.fromStream(streamed);

    Map<String, dynamic> body = {};
    try {
      body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}

    if (response.statusCode != 200) {
      final msg = (body['error'] as Map?)?['message'] as String?;
      throw PostException(
        'Cloudinary không nhận ảnh: ${msg ?? response.statusCode}',
      );
    }

    return CloudinaryUploadResult(
      secureUrl: body['secure_url'] as String,
      publicId: body['public_id'] as String,
      width: (body['width'] as num).toInt(),
      height: (body['height'] as num).toInt(),
    );
  }

  Future<Map<String, dynamic>> _fetchSignature() async {
    final user = _auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null) {
      throw PostException('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại');
    }

    final response = await _client
        .post(
          Uri.parse('${AppConfig.apiBaseUrl}/api/uploads/post-signature'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(_signTimeout);

    Map<String, dynamic> body = {};
    try {
      body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}

    final ok = response.statusCode >= 200 && response.statusCode < 300;
    if (ok && body['success'] == true) {
      return body['data'] as Map<String, dynamic>;
    }
    throw PostException(
      (body['message'] as String?) ??
          'Máy chủ trả về lỗi (${response.statusCode})',
    );
  }
}
