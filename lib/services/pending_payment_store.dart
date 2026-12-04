import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class PendingPaymentStore {
  static const _prefix = 'pending_rider_payment_v1_';
  final FlutterSecureStorage _storage;
  PendingPaymentStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();
  String _key(int actor, int order) => '$_prefix${actor}_$order';
  String newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<Map<String, dynamic>?> read(int actor, int order) async {
    final value = await _storage.read(key: _key(actor, order));
    if (value == null) return null;
    return Map<String, dynamic>.from(jsonDecode(value) as Map);
  }

  Future<void> write(Map<String, dynamic> payment) => _storage.write(
    key: _key(payment['accId'] as int, payment['orderId'] as int),
    value: jsonEncode(payment),
  );
  Future<void> remove(int actor, int order) =>
      _storage.delete(key: _key(actor, order));
  Future<List<Map<String, dynamic>>> list(int actor) async {
    final values = await _storage.readAll();
    final prefix = '$_prefix${actor}_';
    final result = <Map<String, dynamic>>[];
    for (final entry in values.entries) {
      if (entry.key.startsWith(prefix)) {
        result.add(Map<String, dynamic>.from(jsonDecode(entry.value) as Map));
      }
    }
    return result;
  }
}

class PaymentPendingException implements Exception {
  final String message;
  PaymentPendingException([
    this.message = 'Payment status is unconfirmed. Open Pending Payments to check or safely retry it.',
  ]);
  @override
  String toString() => message;
}
