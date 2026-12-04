import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syawla/services/api_service.dart';
import 'package:syawla/services/rider_service.dart';
import 'package:syawla/services/pending_payment_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('interrupted payment survives a new service and retries with the same request ID', () async {
    final api = ApiService();
    final ids = <String>[];
    var fail = true;
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path.endsWith('payment_status.php')) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {'status': 'unknown'},
                },
              ),
            );
          } else if (options.path.endsWith('create_payment.php')) {
            final form = options.data as FormData;
            ids.add(
              form.fields.firstWhere((entry) => entry.key == 'requestId').value,
            );
            if (fail) {
              handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.connectionError,
                ),
              );
            } else {
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'success': true,
                    'data': {'paymentId': 77},
                  },
                ),
              );
            }
          } else {
            handler.next(options);
          }
        },
      ),
    );
    final first = RiderService(apiService: api);
    await expectLater(
      first.createPayment(
        accId: 1,
        orderId: 2,
        paymentAmount: 50,
        paymentType: 'CASH',
      ),
      throwsA(isA<PaymentPendingException>()),
    );
    final second = RiderService(apiService: api);
    final pending = await second.pendingPayments(1);
    expect(pending, hasLength(1));
    fail = false;
    expect((await second.retryPendingPayment(pending.single))['paymentId'], 77);
    expect(ids, hasLength(2));
    expect(ids.first, ids.last);
    expect(await second.pendingPayments(1), isEmpty);
  });

  test('lost response is resolved by status without recording again', () async {
    final api = ApiService();
    var posts = 0;
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path.endsWith('create_payment.php')) {
            posts++;
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.receiveTimeout,
              ),
            );
          } else if (options.path.endsWith('payment_status.php')) {
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'success': true,
                  'data': {
                    'status': 'recorded',
                    'payment': {'paymentId': 91},
                  },
                },
              ),
            );
          } else {
            handler.next(options);
          }
        },
      ),
    );
    final service = RiderService(apiService: api);
    final result = await service.createPayment(
      accId: 1,
      orderId: 3,
      paymentAmount: 20,
      paymentType: 'CASH',
    );
    expect(result['paymentId'], 91);
    expect(posts, 1);
    expect(await service.pendingPayments(1), isEmpty);
  });
}
