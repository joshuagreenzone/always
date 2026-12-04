import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/account.dart';
import 'api_service.dart';

class AuthService {
  AuthService({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;
  static const _storage = FlutterSecureStorage();
  static const _sessionKey = 'syawla_session';

  Future<Account?> restoreSession() async {
    ApiService.setAccessToken(null);
    final saved = await _storage.read(key: _sessionKey);
    if (saved == null) return null;
    try {
      final session = jsonDecode(saved) as Map<String, dynamic>;
      final token = session['token'] as String;
      if (token.isEmpty) throw const FormatException('Empty token');
      final expiry = ApiService.tokenExpiry(token);
      if (expiry != null && !expiry.isAfter(DateTime.now())) {
        await _storage.delete(key: _sessionKey);
        return null;
      }
      final account = Account.fromJson(
        Map<String, dynamic>.from(session['account'] as Map),
      );
      ApiService.setAccessToken(token);
      return account;
    } catch (_) {
      await _storage.delete(key: _sessionKey);
      return null;
    }
  }

  Future<void> logout() async {
    await _storage.delete(key: _sessionKey);
    ApiService.setAccessToken(null);
  }

  Future<Account> login({
    required String username,
    required String password,
  }) async {
    ApiService.setAccessToken(null);
    try {
      final response = await _apiService.dio.post(
        'api/auth/login.php',
        data: {'username': username, 'password': password},
      );
      final body = response.data;
      if (body is! Map || body['success'] != true) {
        throw Exception(
          body is Map ? body['message'] ?? 'Login failed.' : 'Login failed.',
        );
      }

      final token = body['token'];
      final account = body['data'];
      if (token is! String || token.isEmpty || account is! Map) {
        throw Exception('Invalid login response from the server.');
      }

      final signedInAccount = Account.fromJson(
        Map<String, dynamic>.from(account),
      );
      await _storage.write(
        key: _sessionKey,
        value: jsonEncode({'token': token, 'account': account}),
      );
      ApiService.setAccessToken(token);
      return signedInAccount;
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map ? body['message'] : null;
      throw Exception(message is String ? message : _connectionMessage(error));
    }
  }

  String _connectionMessage(DioException error) {
    final host = error.requestOptions.uri.host;
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'Connection to $host timed out. Please try again.',
      DioExceptionType.badCertificate =>
        'Unable to verify the HTTPS certificate for $host. Check your phone date and time.',
      DioExceptionType.badResponse =>
        'Login server returned HTTP ${error.response?.statusCode}. Please contact the administrator.',
      DioExceptionType.cancel =>
        'Login request was cancelled. Please try again.',
      _ =>
        'Unable to reach $host. Check your internet connection and try again.',
    };
  }
}
