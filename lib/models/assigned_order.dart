class AssignedOrderItem {
  final int orderItemId;
  final int bottleTypeId;
  final String bottleType;
  final int quantity;
  final int deliveredQuantity;
  int get remainingQuantity =>
      (quantity - deliveredQuantity).clamp(0, quantity);
  final double unitPrice;
  final double totalAmount;

  const AssignedOrderItem({
    required this.orderItemId,
    required this.bottleTypeId,
    required this.bottleType,
    required this.quantity,
    this.deliveredQuantity = 0,
    required this.unitPrice,
    required this.totalAmount,
  });

  factory AssignedOrderItem.fromJson(Map<String, dynamic> json) {
    final quantity = int.parse(json['Quantity'].toString());
    final unitPrice = double.parse(json['UnitPrice'].toString());
    final savedTotal = json['ItemTotal'] ?? json['TotalAmount'];

    return AssignedOrderItem(
      orderItemId: int.parse(json['OrderItemID'].toString()),
      bottleTypeId: int.parse(json['BottleTypeID'].toString()),
      bottleType: json['BottleType'].toString(),
      quantity: quantity,
      deliveredQuantity: int.tryParse('${json['DeliveredQuantity']}') ?? 0,
      unitPrice: unitPrice,
      totalAmount: savedTotal != null
          ? double.parse(savedTotal.toString())
          : quantity * unitPrice,
    );
  }
}

class AssignedOrder {
  final int orderId;
  final int customerId;
  final String customerName;

  final List<AssignedOrderItem> items;

  final int totalQuantity;
  int get remainingQuantity =>
      items.fold(0, (sum, item) => sum + item.remainingQuantity);
  final double totalAmount;
  final double deliveryFee;
  double get bottleSubtotal => totalAmount - deliveryFee;

  final DateTime orderDateTime;
  final String orderStatus;
  final String paymentStatus;

  final int deliveryId;
  final DateTime deliveryDateTime;
  final String deliveryStatus;

  const AssignedOrder({
    required this.orderId,
    required this.customerId,
    required this.customerName,
    required this.items,
    required this.totalQuantity,
    required this.totalAmount,
    this.deliveryFee = 0,
    required this.orderDateTime,
    required this.orderStatus,
    required this.paymentStatus,
    required this.deliveryId,
    required this.deliveryDateTime,
    required this.deliveryStatus,
  });

  factory AssignedOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['Items'] ?? [];

    final items = (rawItems as List)
        .map(
          (item) => AssignedOrderItem.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();

    final calculatedQuantity = items.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );

    final calculatedAmount = items.fold<double>(
      0,
      (sum, item) => sum + item.totalAmount,
    );

    final deliveryFee = double.tryParse('${json['DeliveryFee']}') ?? 0;

    return AssignedOrder(
      orderId: int.parse(json['OrderID'].toString()),
      customerId: int.parse(json['CustomerID'].toString()),
      customerName: json['CustomerName'].toString(),

      items: items,

      totalQuantity: json['TotalQuantity'] != null
          ? int.parse(json['TotalQuantity'].toString())
          : calculatedQuantity,

      totalAmount: json['TotalAmount'] != null
          ? double.parse(json['TotalAmount'].toString())
          : calculatedAmount + deliveryFee,
      deliveryFee: deliveryFee,

      orderDateTime: DateTime.parse(json['OrderDateTime'].toString()),

      orderStatus: json['OrderStatus'].toString(),
      paymentStatus: json['PaymentStatus'].toString(),

      deliveryId: int.parse(json['DeliveryID'].toString()),

      deliveryDateTime: DateTime.parse(json['DeliveryDateTime'].toString()),

      deliveryStatus: json['DeliveryStatus'].toString(),
    );
  }
}
