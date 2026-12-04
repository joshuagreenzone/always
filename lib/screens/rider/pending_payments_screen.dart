import 'package:flutter/material.dart';

import '../../services/rider_service.dart';

class PendingPaymentsScreen extends StatefulWidget {
  final int accId;
  const PendingPaymentsScreen({super.key, required this.accId});
  @override
  State<PendingPaymentsScreen> createState() => _PendingPaymentsScreenState();
}

class _PendingPaymentsScreenState extends State<PendingPaymentsScreen> {
  final _service = RiderService();
  List<Map<String, dynamic>> _payments = [];
  bool _busy = false;
  String? _message;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final payments = await _service.pendingPayments(widget.accId);
      if (mounted) setState(() => _payments = payments);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Unable to read pending payments on this device.',
        );
      }
    }
  }

  Future<void> _check(
    Map<String, dynamic> payment, {
    bool retry = false,
  }) async {
    setState(() {
      _busy = true;
      _message = retry
          ? 'Safely retrying the original payment...'
          : 'Checking payment status...';
    });
    try {
      final result = retry
          ? await _service.retryPendingPayment(payment)
          : await _service.checkPendingPayment(payment);
      if (!mounted) return;
      setState(
        () => _message = result == null
            ? 'The server has not confirmed this payment. You can safely retry the original request.'
            : 'Payment recorded. Reference: ${result['paymentId']}.',
      );
      await _load();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = error.toString().replaceFirst('Exception: ', ''),
        );
      }
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pending payments')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Check payments that were interrupted before recording another payment for the same order.',
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(_message!),
          ),
        if (_payments.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 20),
            child: Text('No pending payments on this device.'),
          ),
        for (final payment in _payments)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Order #${payment['orderId']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Cash: ₱${(payment['paymentAmount'] as num).toStringAsFixed(2)}',
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _busy ? null : () => _check(payment),
                        child: const Text('Check status'),
                      ),
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _check(payment, retry: true),
                        child: const Text('Retry safely'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
