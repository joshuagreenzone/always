import 'package:dio/dio.dart';

import 'api_service.dart';

class RiderShiftService {
  final ApiService _api;
  RiderShiftService({ApiService? api}) : _api = api ?? ApiService();
  Future<Map<String, dynamic>> _request(
    String method,
    Map<String, dynamic> input,
  ) async {
    try {
      final response = method == 'GET'
          ? await _api.dio.get('api/rider/shift.php', queryParameters: input)
          : await _api.dio.post('api/rider/shift.php', data: input);
      final body = response.data;
      if (body is! Map || body['success'] != true || body['data'] is! Map) {
        throw Exception('Invalid shift response.');
      }
      return Map<String, dynamic>.from(body['data'] as Map);
    } on DioException catch (e) {
      final body = e.response?.data;
      throw Exception(
        body is Map
            ? (body['message'] ?? 'Unable to connect.')
            : 'Unable to connect. Please try again.',
      );
    }
  }

  Future<Map<String, dynamic>> current(int actor) =>
      _request('GET', {'accId': actor, 'action': 'current'});
  Future<Map<String, dynamic>> start(int actor) =>
      _request('POST', {'accId': actor, 'action': 'start'});
  Future<Map<String, dynamic>> preview(int actor, int id) =>
      _request('GET', {'accId': actor, 'action': 'preview', 'shiftId': id});
  Future<Map<String, dynamic>> submit(
    int actor,
    int id,
    int cash,
    String note,
  ) => _request('POST', {
    'accId': actor,
    'action': 'submit',
    'shiftId': id,
    'cashCents': cash,
    'note': note,
  });
}
