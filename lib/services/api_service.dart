import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

class ApiService {
  static const baseUrl = String.fromEnvironment(
    'SYAWLA_API_BASE_URL',
    // Always System: php spark serve --host 0.0.0.0 --port 8081.
    //defaultValue: 'http://192.168.1.36:8081/mobile/',
    // Always UI on the PC's mobile hotspot:
    defaultValue: 'http://192.168.137.1:8081/mobile/',
    // Hosted API: comment the local default above and uncomment this line.
    //defaultValue: 'https://always-system.greenzoneph.com/mobile/',
  );

  static String? _accessToken;
  static Timer? _expiryTimer;
  static void Function()? onSessionExpired;

  ApiService() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (_accessToken != null) {
            options.headers['Authorization'] = 'Bearer $_accessToken';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final sentToken = error.requestOptions.headers['Authorization'];
          if (error.response?.statusCode == 401 &&
              _accessToken != null &&
              sentToken == 'Bearer $_accessToken') {
            expireSession();
          }
          handler.next(error);
        },
      ),
    );
  }

  static void setAccessToken(String? token) {
    _accessToken = token;
    _expiryTimer?.cancel();
    if (token == null) return;
    final expiry = tokenExpiry(token);
    if (expiry != null) {
      final remaining = expiry.difference(DateTime.now());
      _expiryTimer = Timer(
        remaining.isNegative ? Duration.zero : remaining,
        expireSession,
      );
    }
  }

  static DateTime? tokenExpiry(String token) {
    try {
      final payload = token.split('.').first;
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(payload))),
      );
      final expiry = claims is Map ? claims['exp'] : null;
      return expiry is int
          ? DateTime.fromMillisecondsSinceEpoch(expiry * 1000)
          : null;
    } catch (_) {
      return null;
    }
  }

  static void checkSessionExpiry() {
    final token = _accessToken;
    final expiry = token == null ? null : tokenExpiry(token);
    if (expiry != null && !expiry.isAfter(DateTime.now())) expireSession();
  }

  static void expireSession() {
    if (_accessToken == null) return;
    setAccessToken(null);
    onSessionExpired?.call();
  }

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );

  Dio get dio => _dio;
}
