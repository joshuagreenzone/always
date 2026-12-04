import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../models/order_details.dart';
import '../../services/rider_service.dart';
import '../../services/pending_payment_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/delivery_checkout_widgets.dart';
import 'delivery_completion_screen.dart';
import 'payment_screen.dart';
import 'receipt_acknowledgement_screen.dart';

class AccountDeliveryReviewScreen extends StatefulWidget {
  final Account account;
  final int customerId;
  final List<Map<String, dynamic>> bottles;
  final Map<String, dynamic> preview;
  final RiderService riderService;
  const AccountDeliveryReviewScreen({
    super.key,
    required this.account,
    required this.customerId,
    required this.bottles,
    required this.preview,
    required this.riderService,
  });
  @override
  State<AccountDeliveryReviewScreen> createState() =>
      _AccountDeliveryReviewScreenState();
}

class _AccountDeliveryReviewScreenState
    extends State<AccountDeliveryReviewScreen> {
  final _reason = TextEditingController();
  bool _busy = false;
  bool _saved = false;
  List<Map<String, dynamic>> get _allocations =>
      (widget.preview['allocations'] as List)
          .map((value) => Map<String, dynamic>.from(value))
          .toList();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _message(String title, String message) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  Future<void> _confirm() async {
    if (_busy || _saved) return;
    final allocations = _allocations;
    final partial = allocations.any(
      (a) =>
          (a['bottles'] as List).length <
          int.parse('${a['order']['RemainingQuantity']}'),
    );
    if (partial && _reason.text.trim().isEmpty) {
      await _message(
        'Reason required',
        'Enter a reason for the bottles that remain undelivered.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final orders =
          [
            for (final allocation in allocations)
              DeliveryPaymentOrder(
                order: OrderDetails.fromJson(
                  Map<String, dynamic>.from(allocation['order']),
                ),
                collectionLimit: double.parse(
                  '${allocation['collectableAmount']}',
                ),
              ),
          ]..sort((a, b) {
            final date = a.order.orderDateTime.compareTo(b.order.orderDateTime);
            return date != 0
                ? date
                : a.order.orderId.compareTo(b.order.orderId);
          });
      final payment = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentScreen(
            account: widget.account,
            order: orders.first.order,
            scannedBottles: widget.bottles,
            riderService: widget.riderService,
            returnToConfirmation: true,
            deliveryOrders: orders,
            collectAcknowledgement: () => Navigator.push<Map<String, dynamic>>(
              context,
              MaterialPageRoute(
                builder: (_) => ReceiptAcknowledgementScreen(
                  initialReceiverName: orders.first.order.customerName,
                  riderName: widget.account.accName,
                  accId: widget.account.accId,
                  orderId: 0,
                  bottleCount: allocations.fold<int>(
                    0,
                    (sum, a) => sum + (a['bottles'] as List).length,
                  ),
                  pickup: false,
                  deliveryBottles: {
                    for (final allocation in allocations)
                      int.parse('${allocation['order']['OrderID']}'): [
                        for (final bottle in allocation['bottles'])
                          '${bottle['bottleNumber']}',
                      ],
                  },
                ),
              ),
            ),
          ),
        ),
      );
      if (!mounted || payment == null) return;
      final acknowledgement = Map<String, dynamic>.from(
        payment['acknowledgement'] as Map,
      );
      final acknowledgements = <String, dynamic>{
        for (final entry in orders) '${entry.order.orderId}': acknowledgement,
      };
      final reasons = <String, String>{
        for (final entry in orders)
          '${entry.order.orderId}': _reason.text.trim(),
      };
      final paymentAllocations = Map<int, double>.from(
        payment['allocations'] as Map,
      );
      final recorded = <int, double>{};
      final errors = <int, String>{};
      await widget.riderService.accountDelivery(
        accId: widget.account.accId,
        customerId: widget.customerId,
        bottles: widget.bottles,
        action: 'complete',
        snapshot: widget.preview['snapshot'] as String,
        acknowledgements: acknowledgements,
        incompleteReasons: reasons,
      );
      _saved = true;
      if (!mounted) return;
      for (final allocation in allocations) {
        final order = OrderDetails.fromJson(
          Map<String, dynamic>.from(allocation['order']),
        );
        final amount = paymentAllocations[order.orderId] ?? 0;
        if (amount <= 0) continue;
        try {
          await widget.riderService.createPayment(
            accId: widget.account.accId,
            orderId: order.orderId,
            paymentAmount: amount,
            paymentType: payment['type'] as String,
            receiptImage: payment['receipt'] as File?,
            notes: payment['notes'] as String?,
          );
          recorded[order.orderId] = amount;
        } catch (error) {
          errors[order.orderId] =
              (error is PaymentPendingException ? 'Status unconfirmed. ' : '') +
              error.toString().replaceFirst('Exception: ', '');
        }
        if (!mounted) return;
      }
      final results = <String>[];
      for (final entry in orders) {
        final id = entry.order.orderId;
        final allocation = allocations.firstWhere(
          (a) => int.parse('${a['order']['OrderID']}') == id,
        );
        final count = (allocation['bottles'] as List).length;
        final remaining =
            int.parse('${allocation['order']['RemainingQuantity']}') - count;
        String balance;
        try {
          final current = await widget.riderService.getOrderDetails(
            orderId: id,
            accId: widget.account.accId,
          );
          balance = current.outstandingAmount == null
              ? 'unavailable'
              : '\u20B1${current.outstandingAmount!.toStringAsFixed(2)}';
        } catch (_) {
          balance = 'unavailable; refresh order details';
        }
        results.add(
          'Order #$id: $count delivered, $remaining bottles remaining.\n'
          'Payment recorded: \u20B1${(recorded[id] ?? 0).toStringAsFixed(2)}. Balance due: $balance.'
          '${errors.containsKey(id) ? '\nPayment needs attention: ${errors[id]}. Check Pending Payments before recording another payment.' : ''}',
        );
      }
      if (!mounted) return;
      await showDeliveryCompletionScreen(
        context: context,
        riderService: widget.riderService,
        accId: widget.account.accId,
        orderIds: orders.map((entry) => entry.order.orderId).toList(),
        title: 'Delivery complete',
        message:
            '${acknowledgement['skipped'] == true ? 'Acknowledgement skipped.' : 'Acknowledgement signed.'}\n\n'
            'Total payment recorded: \u20B1${recorded.values.fold<double>(0, (sum, amount) => sum + amount).toStringAsFixed(2)}\n\n'
            '${results.join('\n\n')}',
      );
    } catch (error) {
      if (mounted) {
        await _message(
          'Unable to save deliveries',
          error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allocations = _allocations;
    final count = allocations.fold<int>(
      0,
      (sum, a) => sum + (a['bottles'] as List).length,
    );
    final total = allocations.fold<double>(
      0,
      (sum, a) => sum + double.parse('${a['collectableAmount']}'),
    );
    final customer = allocations.isEmpty
        ? 'Customer'
        : '${allocations.first['order']['CustomerName']}';
    return PopScope(
      canPop: !_busy && !_saved,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Review account delivery'),
          backgroundColor: AppColors.background,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            const DeliveryCheckoutProgress(step: 0),
            Container(
              padding: const EdgeInsets.all(24),
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryDark, AppColors.primary],
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.local_shipping_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    customer,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${allocations.length} orders  /  $count bottles this visit',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: Colors.white24),
                  ),
                  const Text(
                    'Total due this visit',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '\u20B1${total.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              'Delivery breakdown',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Oldest matching orders are filled first. Only scanned bottles will be saved.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            for (final allocation in allocations)
              _orderCard(context, allocation),
            DeliveryCheckoutCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Remaining bottles',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'If this visit leaves bottles undelivered, tell us why.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _reason,
                    enabled: !_busy,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Reason for remaining bottles',
                      alignLabelWithHint: true,
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SafeArea(
            minimum: const EdgeInsets.all(20),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _busy || _saved ? null : _confirm,
              icon: const Icon(Icons.arrow_forward, size: 20),
              label: Text(_busy ? 'Please wait...' : 'Continue to payment'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _orderCard(BuildContext context, Map<String, dynamic> allocation) {
    final order = OrderDetails.fromJson(
      Map<String, dynamic>.from(allocation['order']),
    );
    final bottles = allocation['bottles'] as List;
    final remaining =
        int.parse('${allocation['order']['RemainingQuantity']}') -
        bottles.length;
    final typeCounts = <int, int>{};
    for (final bottle in bottles) {
      final id = int.parse('${bottle['bottleTypeId']}');
      typeCounts[id] = (typeCounts[id] ?? 0) + 1;
    }
    return DeliveryCheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Order #${order.orderId}',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: (remaining > 0 ? AppColors.warning : AppColors.success)
                      .withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  remaining > 0 ? 'Partial delivery' : 'All bottles allocated',
                  style: TextStyle(
                    fontSize: 12,
                    color: remaining > 0
                        ? AppColors.primaryDark
                        : AppColors.success,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${item.bottleType}: ${item.deliveredQuantity} delivered before, ${typeCounts[item.bottleTypeId] ?? 0} this visit',
              ),
            ),
          Text(
            '${bottles.length} scanned / $remaining remaining',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const Divider(height: 28),
          const Text(
            'Due this visit',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          Text(
            '\u20B1${double.parse('${allocation['collectableAmount']}').toStringAsFixed(2)}',
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Delivery fee: \u20B1${order.deliveryFee.toStringAsFixed(2)}  /  Order total: \u20B1${order.totalAmount.toStringAsFixed(2)}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            title: const Text(
              'Scanned bottle numbers',
              style: TextStyle(fontSize: 14),
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final bottle in bottles)
                      Chip(label: Text('${bottle['bottleNumber']}')),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
