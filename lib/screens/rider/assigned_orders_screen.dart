import '../../widgets/common/bottle_list_filters.dart';
import 'account_delivery_screen.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../widgets/common/rider_order_list.dart';

import '../../models/account.dart';
import '../../models/assigned_order.dart';
import '../../services/rider_service.dart';

import 'order_details_screen.dart';

class AssignedOrdersScreen extends StatefulWidget {
  final Account account;
  final RiderService? riderService;
  final int? customerId;
  final String? customerName;

  const AssignedOrdersScreen({
    super.key,
    required this.account,
    this.riderService,
    this.customerId,
    this.customerName,
  });

  @override
  State<AssignedOrdersScreen> createState() => _AssignedOrdersScreenState();
}

class _AssignedOrdersScreenState extends State<AssignedOrdersScreen> {
  late final RiderService _riderService = widget.riderService ?? RiderService();

  bool _isLoading = true;
  String? _errorMessage;
  List<AssignedOrder> _orders = [];
  String? _filterType;
  DateTime? _filterDate;

  bool _matches(AssignedOrder order) =>
      (_filterType == null ||
          order.items.any((item) => item.bottleType == _filterType)) &&
      (_filterDate == null ||
          DateUtils.isSameDay(order.deliveryDateTime.toLocal(), _filterDate));

  Widget get _filters => BottleListFilters(
    types: _orders.expand(
      (order) => order.items.map((item) => item.bottleType),
    ),
    type: _filterType,
    date: _filterDate,
    dateLabel: 'Delivery date',
    onTypeChanged: (value) => setState(() => _filterType = value),
    onDateChanged: (value) => setState(() => _filterDate = value),
  );
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final orders = await _riderService.getAssignedOrders(
        widget.account.accId,
      );

      if (!mounted) return;

      setState(() {
        _orders = orders;

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.customerId == null) {
      final accounts = <int, List<AssignedOrder>>{};
      for (final order in _orders.where(_matches)) {
        accounts.putIfAbsent(order.customerId, () => []).add(order);
      }
      final query = _searchController.text.trim().toLowerCase();
      final matchingAccounts = accounts.entries
          .where(
            (entry) =>
                entry.value.first.customerName.toLowerCase().contains(query),
          )
          .toList();
      return RiderOrderList(
        title: 'Assigned Deliveries',
        filters: _filters,
        summary: 'Accounts with assigned orders',
        count: matchingAccounts.length,
        countLabel: 'account',
        searchField: TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search accounts',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(_searchController.clear),
                  ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        loading: _isLoading,
        error: _errorMessage,
        emptyMessage: query.isEmpty
            ? 'No deliveries match the current filters.'
            : 'No accounts match your search.',
        onRefresh: _loadOrders,
        orders: matchingAccounts.map((entry) {
          final customer = entry.value.first.customerName;
          final count = entry.value.length;
          return Card(
            key: ValueKey(entry.key),
            color: Colors.white,
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const Icon(Icons.person_outline, color: riderOrderBlue),
              title: Text(customer),
              subtitle: Text('$count ${count == 1 ? 'order' : 'orders'}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AccountDeliveryScreen(
                      account: widget.account,
                      riderService: _riderService,
                      customerId: entry.key,
                      customerName: customer,
                    ),
                  ),
                );
                if (mounted) await _loadOrders();
              },
            ),
          );
        }).toList(),
      );
    }
    final customerOrders = _orders
        .where(
          (order) => order.customerId == widget.customerId && _matches(order),
        )
        .toList();
    return RiderOrderList(
      title: widget.customerName ?? 'Account orders',
      filters: _filters,
      summary: 'Ready for delivery',
      count: customerOrders.length,
      loading: _isLoading,
      error: _errorMessage,
      emptyMessage: 'No assigned deliveries.',
      onRefresh: _loadOrders,
      orders: customerOrders
          .map(
            (order) => RiderOrderCard(
              key: ValueKey(order.deliveryId),
              orderId: order.orderId,
              customer: order.customerName,
              highlightCustomer: true,
              icon: Icons.local_shipping_outlined,
              badge: RiderOrderBadge(
                label: switch (order.paymentStatus.toUpperCase()) {
                  'PAID' => 'Paid',
                  'PARTIALLY_PAID' => 'Partial',
                  'UNPAID' => 'Unpaid',
                  _ => order.paymentStatus.replaceAll('_', ' '),
                },
                paid: order.paymentStatus.toUpperCase() == 'PAID',
              ),
              details: [
                ...order.items.map(
                  (item) => RiderOrderDetail(
                    label: 'Bottles',
                    value: '${item.quantity} × ${item.bottleType}',
                  ),
                ),
                RiderOrderDetail(
                  label: 'Total bottles',
                  value: '${order.totalQuantity}',
                ),
                RiderOrderDetail(
                  label: 'Delivery fee',
                  value: '\u20B1${order.deliveryFee.toStringAsFixed(2)}',
                ),
                RiderOrderDetail(
                  label: 'Total',
                  value: '₱${order.totalAmount.toStringAsFixed(2)}',
                ),
                RiderOrderDetail(
                  label: 'Scheduled',
                  value: DateFormat('MMM d · h:mm a')
                      .format(order.deliveryDateTime.toLocal()),
                ),
                RiderOrderDetail(
                  label: 'Status',
                  value: order.deliveryStatus.replaceAll('_', ' '),
                ),
              ],
              action: 'View Order',
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderDetailsScreen(
                      account: widget.account,
                      order: order,
                    ),
                  ),
                );
                if (mounted) await _loadOrders();
              },
            ),
          )
          .toList(),
    );
  }
}
