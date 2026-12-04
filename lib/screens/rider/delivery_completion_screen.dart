import '../../widgets/common/skeleton.dart';

import 'package:flutter/material.dart';

import '../../services/rider_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/order_receipt.dart';

/// Replace the checkout stack only after delivery and payment requests finish.
Future<void> showDeliveryCompletionScreen({
  required BuildContext context,
  required String title,
  required String message,
  required RiderService riderService,
  required int accId,
  required List<int> orderIds,
}) => Navigator.of(context).pushAndRemoveUntil<void>(
  MaterialPageRoute(
    builder: (_) => DeliveryCompletionScreen(
      title: title,
      message: message,
      riderService: riderService,
      accId: accId,
      orderIds: orderIds,
    ),
  ),
  (route) => route.isFirst,
);

class DeliveryCompletionScreen extends StatefulWidget {
  final String title;
  final String message;
  final RiderService riderService;
  final int accId;
  final List<int> orderIds;
  const DeliveryCompletionScreen({
    super.key,
    required this.title,
    required this.message,
    required this.riderService,
    required this.accId,
    required this.orderIds,
  });

  @override
  State<DeliveryCompletionScreen> createState() =>
      _DeliveryCompletionScreenState();
}

class _DeliveryCompletionScreenState extends State<DeliveryCompletionScreen> {
  bool _leaving = false;

  Future<void> _finish() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _leaving,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _finish();
    },
    child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Delivery receipt'),
        backgroundColor: AppColors.background,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.success,
            child: Icon(Icons.check_rounded, color: Colors.white, size: 32),
          ),
          const SizedBox(height: 12),
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your delivery has been saved. The receipts below reflect the latest payments and balances.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          if (widget.message.contains('Payment needs attention'))
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Some payments need attention. Check Pending Payments before recording another payment.',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: ExpansionTile(
              title: const Text('Delivery details'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(widget.message),
                ),
              ],
            ),
          ),
          for (final id in widget.orderIds)
            _UpdatedReceipt(
              key: ValueKey(id),
              service: widget.riderService,
              accId: widget.accId,
              orderId: id,
            ),
        ],
      ),
      bottomNavigationBar: Container(
        color: Colors.white,
        child: SafeArea(
          minimum: const EdgeInsets.all(20),
          child: FilledButton.icon(
            onPressed: _finish,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(Icons.check),
            label: const Text('Done'),
          ),
        ),
      ),
    ),
  );
}

class _UpdatedReceipt extends StatefulWidget {
  final RiderService service;
  final int accId;
  final int orderId;
  const _UpdatedReceipt({
    super.key,
    required this.service,
    required this.accId,
    required this.orderId,
  });

  @override
  State<_UpdatedReceipt> createState() => _UpdatedReceiptState();
}

class _UpdatedReceiptState extends State<_UpdatedReceipt>
    with AutomaticKeepAliveClientMixin {
  late Future<Map<String, dynamic>> _receipt;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _receipt = widget.service.getReceipt(
      accId: widget.accId,
      orderId: widget.orderId,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _receipt,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Skeleton(),
            );
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Column(
              children: [
                Text(
                  'Order #${widget.orderId} is saved. Unable to load the updated receipt.',
                ),
                TextButton(
                  onPressed: () => setState(_load),
                  child: const Text('Retry receipt'),
                ),
              ],
            );
          }
          return OrderReceipt(receipt: snapshot.data!);
        },
      ),
    );
  }
}
