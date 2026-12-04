import '../../widgets/common/skeleton.dart';
import 'package:flutter/material.dart';

import '../../models/account.dart';
import '../../models/order_details.dart';
import '../../services/rider_service.dart';
import 'delivery_scan_screen.dart';

/// Loads current remaining quantities before starting one customer scan batch.
class AccountDeliveryScreen extends StatefulWidget {
  final Account account;
  final int customerId;
  final String customerName;
  final RiderService riderService;
  const AccountDeliveryScreen({
    super.key,
    required this.account,
    required this.customerId,
    required this.customerName,
    required this.riderService,
  });

  @override
  State<AccountDeliveryScreen> createState() => _AccountDeliveryScreenState();
}

class _AccountDeliveryScreenState extends State<AccountDeliveryScreen> {
  late Future<OrderDetails> _order = _load();
  Future<OrderDetails> _load() async {
    final assigned = (await widget.riderService.getAssignedOrders(
      widget.account.accId,
    )).where((order) => order.customerId == widget.customerId).toList();
    final orders = await Future.wait(
      assigned.map(
        (order) => widget.riderService.getOrderDetails(
          orderId: order.orderId,
          accId: widget.account.accId,
        ),
      ),
    );
    if (orders.isEmpty) {
      throw Exception('No remaining deliveries for this account.');
    }
    final items = <OrderItemDetails>[
      for (final order in orders)
        for (final item in order.items)
          if (item.remainingQuantity > 0)
            OrderItemDetails(
              orderItemId: item.orderItemId,
              bottleTypeId: item.bottleTypeId,
              bottleType: item.bottleType,
              quantity: item.remainingQuantity,
              unitPrice: item.unitPrice,
              totalAmount: item.remainingQuantity * item.unitPrice,
            ),
    ];
    if (items.isEmpty) {
      throw Exception('All bottles have already been delivered.');
    }
    final first = orders.first;
    return OrderDetails(
      orderId: first.orderId,
      customerId: widget.customerId,
      customerName: widget.customerName,
      items: items,
      totalQuantity: items.fold(0, (sum, item) => sum + item.quantity),
      totalAmount: orders.fold(0, (sum, order) => sum + order.totalAmount),
      orderDateTime: first.orderDateTime,
      orderStatus: first.orderStatus,
      paymentStatus: first.paymentStatus,
      deliveryId: first.deliveryId,
      deliveryDateTime: first.deliveryDateTime,
      deliveryStatus: first.deliveryStatus,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<OrderDetails>(
    future: _order,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return DeliveryScanScreen(
          account: widget.account,
          order: snapshot.data!,
          accountCustomerId: widget.customerId,
          riderService: widget.riderService,
        );
      }
      return Scaffold(
        appBar: AppBar(title: Text(widget.customerName)),
        body: Center(
          child: snapshot.hasError
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        snapshot.error.toString().replaceFirst(
                          'Exception: ',
                          '',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: () => setState(() => _order = _load()),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : const Skeleton(),
        ),
      );
    },
  );
}
