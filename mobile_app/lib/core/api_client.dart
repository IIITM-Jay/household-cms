import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  // Use your laptop's Wi-Fi IP so both laptop and phone can reach it
  static const String baseUrl = 'https://household-cms.onrender.com';
  static const _storage = FlutterSecureStorage();
  static String? _webToken;

  static final Dio dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 10),
  ))
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );

  static Future<void> saveToken(String token) async {
    if (kIsWeb) {
      _webToken = token;
      return;
    }
    await _storage.write(key: 'access_token', value: token);
  }

  static Future<void> clearToken() async {
    if (kIsWeb) {
      _webToken = null;
      return;
    }
    await _storage.delete(key: 'access_token');
  }

  static Future<String?> getToken() async {
    if (kIsWeb) return _webToken;
    return _storage.read(key: 'access_token');
  }
}
