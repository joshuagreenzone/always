import 'dart:io';

import 'package:dio/dio.dart';

import '../models/assigned_order.dart';
import '../models/order_details.dart';
import '../models/pickup_order.dart';
import 'api_service.dart';
import 'pending_payment_store.dart';

class RiderService {
  final ApiService _apiService;
  RiderService({ApiService? apiService})
    : _apiService = apiService ?? ApiService();
  List<Map<String, dynamic>> dispenserAssignments = [];

  // ============================================================
  // ASSIGNED ORDERS
  // ============================================================

  Future<List<AssignedOrder>> getAssignedOrders(int accId) async {
    try {
      final response = await _apiService.dio.get(
        'api/rider/get_assigned_orders.php',
        queryParameters: {'accId': accId},
      );

      if (response.data['success'] != true) {
        throw Exception(
          response.data['message']?.toString() ??
              'Unable to load assigned orders.',
        );
      }

      final List<dynamic> data = response.data['data'] ?? [];
      dispenserAssignments =
          (response.data['dispenserAssignments'] as List? ?? [])
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();

      return data
          .map(
            (item) => AssignedOrder.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
    } on DioException catch (e) {
      throw Exception(_getDioMessage(e));
    }
  }

  // ============================================================
  // ORDER DETAILS
  // ============================================================

  Future<OrderDetails> getOrderDetails({
    required int orderId,
    required int accId,
  }) async {
    try {
      final response = await _apiService.dio.get(
        'api/rider/get_order_details.php',
        queryParameters: {'orderId': orderId, 'accId': accId},
      );

      if (response.data['success'] != true) {
        throw Exception(
          response.data['message']?.toString() ??
              'Unable to load order details.',
        );
      }

      return OrderDetails.fromJson(
        Map<String, dynamic>.from(response.data['data']),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        throw Exception('Order not found or not assigned to this rider.');
      }

      throw Exception(_getDioMessage(e));
    }
  }

  // ============================================================
  // SCAN DELIVERY BOTTLE
  // ============================================================
  //
  // Kept for compatibility with existing project code.
  //
  // The temporary delivery scanning flow should not call this
  // method because it saves a scan immediately on the server.
  // Instead, collect bottle numbers and GPS data in memory and
  // submit them together through completeDelivery().
  //

  Future<Map<String, dynamic>> scanDeliveryBottle({
    required int accId,
    required int orderId,
    required int deliveryId,
    required String bottleNumber,
    required double latitude,
    required double longitude,
    required double accuracy,
    String? jumpReason,
    int? previousScanEventId,
  }) async {
    try {
      final response = await _apiService.dio.post(
        'api/rider/scan_delivery_bottle.php',
        data: {
          'accId': accId,
          'orderId': orderId,
          'deliveryId': deliveryId,
          'bottleNumber': bottleNumber,
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'jumpReason': jumpReason,
          'previousScanEventId': previousScanEventId,
        },
      );

      if (response.data['success'] != true) {
        throw Exception(
          response.data['message']?.toString() ?? 'Bottle scan was rejected.',
        );
      }

      return Map<String, dynamic>.from(response.data['data'] ?? {});
    } on DioException catch (e) {
      final responseData = e.response?.data;

      if (responseData is Map && responseData['message'] != null) {
        throw Exception(responseData['message'].toString());
      }

      if (_isConnectionError(e)) {
        throw Exception('Unable to connect to the server.');
      }

      throw Exception('Bottle scan failed. Please try again.');
    }
  }

  // ============================================================
  // PAYMENT
  // ============================================================

  static final Set<String> _activePaymentOrders = {};
  final PendingPaymentStore _pendingPayments = PendingPaymentStore();

  Future<List<Map<String, dynamic>>> pendingPayments(int accId) =>
      _pendingPayments.list(accId);

  Future<Map<String, dynamic>?> checkPendingPayment(
    Map<String, dynamic> payment,
  ) async {
    final response = await _apiService.dio.get(
      'api/rider/payment_status.php',
      queryParameters: {
        'accId': payment['accId'],
        'requestId': payment['requestId'],
      },
    );
    final body = response.data;
    if (body is! Map || body['success'] != true || body['data'] is! Map) {
      throw PaymentPendingException(
        'Unable to check payment status. Try again when connected.',
      );
    }
    final data = body['data'] as Map;
    if (data['status'] != 'recorded' || data['payment'] is! Map) return null;
    await _pendingPayments.remove(
      payment['accId'] as int,
      payment['orderId'] as int,
    );
    return Map<String, dynamic>.from(data['payment'] as Map);
  }

  Future<Map<String, dynamic>> retryPendingPayment(
    Map<String, dynamic> payment,
  ) => createPayment(
    accId: payment['accId'] as int,
    orderId: payment['orderId'] as int,
    paymentAmount: (payment['paymentAmount'] as num).toDouble(),
    paymentType: payment['paymentType'] as String,
    notes: payment['notes'] as String?,
  );

  Future<Map<String, dynamic>> createPayment({
    required int accId,
    required int orderId,
    required double paymentAmount,
    required String paymentType,
    File? receiptImage,
    String? notes,
  }) async {
    if (paymentType != 'CASH') {
      throw Exception('Riders can record cash payments only.');
    }
    final key = '$accId:$orderId';
    if (!_activePaymentOrders.add(key)) {
      throw PaymentPendingException('This payment is already being checked.');
    }
    try {
      var pending = await _pendingPayments.read(accId, orderId);
      final cents = (paymentAmount * 100).round();
      if (cents <= 0) throw Exception('Payment amount must be at least 0.01.');
      final cleanNotes = (notes ?? '').trim();
      if (pending != null &&
          ((pending['paymentAmount'] as num).toDouble() != cents / 100 ||
              pending['notes'] != cleanNotes)) {
        throw PaymentPendingException(
          'An earlier payment for this order is unconfirmed. Check it in Pending Payments before recording another.',
        );
      }
      pending ??= {
        'requestId': _pendingPayments.newId(),
        'accId': accId,
        'orderId': orderId,
        'paymentAmount': cents / 100,
        'paymentType': 'CASH',
        'notes': cleanNotes,
      };
      await _pendingPayments.write(pending);
      try {
        final response = await _apiService.dio.post(
          'api/rider/create_payment.php',
          data: FormData.fromMap(pending),
          options: Options(contentType: 'multipart/form-data'),
        );
        final body = response.data;
        if (body is! Map || body['success'] != true || body['data'] is! Map) {
          throw PaymentPendingException();
        }
        await _pendingPayments.remove(accId, orderId);
        return Map<String, dynamic>.from(body['data'] as Map);
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        if (status != null &&
            status >= 400 &&
            status < 500 &&
            status != 401 &&
            status != 408 &&
            status != 429) {
          final body = error.response?.data;
          if (status == 409 &&
              body is Map &&
              '${body['message']}'.contains(
                'does not match its original details',
              )) {
            throw PaymentPendingException(
              'This request conflicts with a recorded payment. Contact the office before retrying.',
            );
          }
          await _pendingPayments.remove(accId, orderId);
          throw Exception(
            body is Map
                ? body['message'] ?? 'Payment was rejected.'
                : 'Payment was rejected.',
          );
        }
        try {
          final result = await checkPendingPayment(pending);
          if (result != null) return result;
        } catch (_) {
          /* Keep the request for later recovery. */
        }
        throw PaymentPendingException();
      }
    } finally {
      _activePaymentOrders.remove(key);
    }
  }

  // ============================================================
  // COMPLETE DELIVERY
  // ============================================================
  //
  // The rider scans bottles and temporarily stores the results
  // in Flutter memory.
  //
  // On confirmation, this method submits all scanned bottles in
  // one request. The PHP endpoint must validate the bottles and
  // commit the delivery records inside a database transaction.
  //
  // For partial deliveries:
  // - incompleteReason is required.
  // - Only scanned and validated bottles are recorded as delivered.
  // - The delivery is marked INCOMPLETE.
  // - Undelivered bottles are not automatically rescheduled.
  //
  // Example bottle:
  // {
  //   "bottleNumber": "BTL001",
  //   "latitude": 13.12345678,
  //   "longitude": 121.12345678,
  //   "accuracy": 8.5
  // }
  //

  Future<Map<String, dynamic>> getReceipt({
    required int accId,
    required int orderId,
  }) async {
    final response = await _apiService.dio.get(
      'api/rider/get_receipt.php',
      queryParameters: {'accId': accId, 'orderId': orderId},
    );
    if (response.data is! Map || response.data['success'] != true) {
      throw Exception('Unable to load receipt.');
    }
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<Map<String, dynamic>> accountDelivery({
    required int accId,
    required int customerId,
    required List<Map<String, dynamic>> bottles,
    String action = 'preview',
    String? snapshot,
    Map<String, dynamic>? acknowledgements,
    Map<String, String>? incompleteReasons,
  }) async {
    try {
      final response = await _apiService.dio.post(
        'api/rider/account_delivery.php',
        data: {
          'accId': accId,
          'customerId': customerId,
          'bottles': bottles,
          'action': action,
          'snapshot': snapshot,
          'acknowledgements': acknowledgements,
          'incompleteReasons': incompleteReasons,
        },
      );
      if (response.data is! Map || response.data['success'] != true) {
        throw Exception(
          response.data is Map
              ? response.data['message']
              : 'Invalid account delivery response.',
        );
      }
      return Map<String, dynamic>.from(response.data['data']);
    } on DioException catch (error) {
      throw Exception(
        error.response?.data is Map
            ? error.response!.data['message']
            : 'Unable to connect to the server.',
      );
    }
  }

  Future<Map<String, dynamic>> completeDelivery({
    required Map<String, dynamic> acknowledgement,
    required int accId,
    required int orderId,
    required int deliveryId,
    required List<Map<String, dynamic>> bottles,
    String? incompleteReason,
  }) async {
    final String reason = incompleteReason?.trim() ?? '';

    if (bottles.isEmpty) {
      throw Exception('Scan at least one bottle before confirming delivery.');
    }

    if (reason.isEmpty && incompleteReason != null) {
      throw Exception('Please provide a reason for the incomplete delivery.');
    }

    try {
      final response = await _apiService.dio.post(
        'api/rider/complete_delivery.php',
        data: {
          'acknowledgement': acknowledgement,
          'accId': accId,
          'orderId': orderId,
          'deliveryId': deliveryId,
          'bottles': bottles,
          'incompleteReason': reason.isEmpty ? null : reason,
        },
      );

      if (response.data is! Map || response.data['success'] != true) {
        throw Exception(
          response.data is Map
              ? response.data['message']?.toString() ??
                    'Unable to complete delivery.'
              : 'Unable to complete delivery.',
        );
      }

      return Map<String, dynamic>.from(response.data['data'] ?? {});
    } on DioException catch (e) {
      if (e.response?.data is Map && e.response?.data['message'] != null) {
        throw Exception(e.response?.data['message'].toString());
      }

      if (_isConnectionError(e)) {
        throw Exception('Unable to connect to the server.');
      }

      throw Exception('Unable to complete delivery. Please try again.');
    }
  }

  // ============================================================
  // PICKUP ORDERS
  // ============================================================

  Future<PickupOrder> getPickupOrderForBottle(
    int accId,
    String bottleNumber, {
    int? expectedOrderId,
    int? expectedDeliveryId,
  }) async {
    try {
      final response = await _apiService.dio.get(
        'api/rider/get_pickup_orders.php',
        queryParameters: {
          'accId': accId,
          'bottleNumber': bottleNumber,
          'orderId': ?expectedOrderId,
          'deliveryId': ?expectedDeliveryId,
        },
      );
      final body = response.data;
      if (body is! Map || body['success'] != true) {
        throw Exception(
          body is Map
              ? body['message'] ?? 'Unable to find pickup order.'
              : 'Invalid pickup response.',
        );
      }
      final rows = body['data'];
      if (body['matchedBottleNumber'] != bottleNumber) {
        throw Exception(
          'Update the mobile API to support pickup by bottle scan.',
        );
      }
      if (rows is! List || rows.length != 1) {
        throw Exception(
          'No pending pickup assigned to you was found for this bottle. For an unregistered bottle, select its order from Assigned Orders first.',
        );
      }
      return PickupOrder.fromJson(Map<String, dynamic>.from(rows.single));
    } on DioException catch (error) {
      final body = error.response?.data;
      throw Exception(
        body is Map
            ? body['message'] ?? 'Unable to find pickup order.'
            : 'Unable to connect to the server.',
      );
    }
  }

  Future<List<PickupOrder>> getPickupOrders(int accId) async {
    try {
      final response = await _apiService.dio.get(
        'api/rider/get_pickup_orders.php',
        queryParameters: {'accId': accId},
      );

      if (response.data['success'] != true) {
        throw Exception(
          response.data['message']?.toString() ??
              'Unable to load pickup orders.',
        );
      }

      final List<dynamic> data = response.data['data'] ?? [];

      return data
          .map((item) => PickupOrder.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } on DioException catch (e) {
      if (e.response?.data is Map && e.response?.data['message'] != null) {
        throw Exception(e.response?.data['message'].toString());
      }

      if (_isConnectionError(e)) {
        throw Exception('Unable to connect to the server.');
      }

      throw Exception('Unable to load pickup orders.');
    }
  }

  // ============================================================
  // COMPLETE PICKUP
  // ============================================================
  //
  // Pickup bottles are collected temporarily in the scanner
  // screen and submitted together when the rider confirms.
  //

  Future<Map<String, dynamic>> completePickup({
    required Map<String, dynamic> acknowledgement,
    required int accId,
    required int orderId,
    required int deliveryId,
    required List<Map<String, dynamic>> bottles,
  }) async {
    try {
      final response = await _apiService.dio.post(
        'api/rider/complete_pickup.php',
        data: {
          'acknowledgement': acknowledgement,
          'accId': accId,
          'orderId': orderId,
          'deliveryId': deliveryId,
          'bottles': bottles,
        },
      );

      if (response.data is! Map || response.data['success'] != true) {
        throw Exception(
          response.data is Map
              ? response.data['message']?.toString() ??
                    'Unable to complete pickup.'
              : 'Unable to complete pickup.',
        );
      }

      return Map<String, dynamic>.from(response.data['data'] ?? {});
    } on DioException catch (e) {
      if (e.response?.data is Map && e.response?.data['message'] != null) {
        throw Exception(e.response?.data['message'].toString());
      }

      if (_isConnectionError(e)) {
        throw Exception('Unable to connect to the server.');
      }

      throw Exception('Unable to complete pickup. Please try again.');
    }
  }

  // ============================================================
  // ERROR HELPERS
  // ============================================================

  bool _isConnectionError(DioException e) {
    return e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError;
  }

  String _getDioMessage(DioException e) {
    final body = e.response?.data;
    if (body is Map &&
        body['message'] is String &&
        (body['message'] as String).trim().isNotEmpty) {
      return body['message'] as String;
    }
    if (e.response?.statusCode == 400) {
      return 'The request was not accepted. Check the order details and try again.';
    }

    if (e.response?.statusCode == 500) {
      return 'Server error. Please try again.';
    }

    if (_isConnectionError(e)) {
      return 'Unable to connect to the server.';
    }

    return 'Unable to complete the request. Please try again.';
  }
}
