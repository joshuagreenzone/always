import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syawla/services/api_service.dart';
import 'package:syawla/services/rider_service.dart';

void main() {
  for (final message in [
    'Wrong bottle type. This order requires Round, but the scanned bottle is Slim.',
    'This delivery is assigned to another rider.',
  ]) {
    test('preserves the specific API error: $message', () async {
      final api = ApiService();
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.badResponse,
              response: Response(
                requestOptions: options,
                statusCode: 400,
                data: {'success': false, 'message': message},
              ),
            ),
          ),
        ),
      );
      await expectLater(
        RiderService(apiService: api).getAssignedOrders(2),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            'Exception: $message',
          ),
        ),
      );
    });
  }
}
