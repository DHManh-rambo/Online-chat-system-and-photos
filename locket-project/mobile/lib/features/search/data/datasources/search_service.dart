import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../core/errors/search_exception.dart';
import '../../../../shared/models/public_profile.dart';

/// Gọi API tìm người dùng của backend: GET /api/search/users?q=...
class SearchService {
  SearchService({FirebaseAuth? auth, http.Client? client})
    : _auth = auth ?? FirebaseAuth.instance,
      _client = client ?? http.Client();

  final FirebaseAuth _auth;
  final http.Client _client;

  static const _requestTimeout = Duration(seconds: 15);

  Future<List<PublicProfile>> searchUsers(String query) {
    return _guard(() async {
      final token = await _idToken();

      final uri = Uri.parse(
        '${AppConfig.apiBaseUrl}/api/search/users',
      ).replace(queryParameters: {'q': query});

      final response = await _client
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(_requestTimeout);

      final body = _decode(response);
      final data = body['data'] as Map<String, dynamic>? ?? const {};
      final users = data['users'] as List<dynamic>? ?? const [];

      return users
          .whereType<Map<String, dynamic>>()
          .map(PublicProfile.fromMap)
          .toList();
    });
  }

  Future<String> _idToken() async {
    final token = await _auth.currentUser?.getIdToken();
    if (token == null) {
      throw SearchException(
        'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại',
      );
    }
    return token;
  }

  /// Backend luôn trả { success, data } hoặc { success: false, message }.
  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body = {};
    try {
      body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}

    final ok = response.statusCode >= 200 && response.statusCode < 300;
    if (ok && body['success'] == true) return body;

    throw SearchException(
      (body['message'] as String?) ??
          'Máy chủ trả về lỗi (${response.statusCode})',
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on SearchException {
      rethrow;
    } on TimeoutException {
      throw SearchException('Máy chủ phản hồi quá lâu, vui lòng thử lại');
    } on SocketException {
      throw SearchException('Không kết nối được máy chủ');
    } on http.ClientException {
      throw SearchException('Không kết nối được máy chủ');
    } catch (e) {
      debugPrint('[SearchService] $e');
      throw SearchException('Đã có lỗi xảy ra, vui lòng thử lại');
    }
  }
}
