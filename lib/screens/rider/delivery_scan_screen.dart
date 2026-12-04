import '../../services/rider_service.dart';
import 'account_delivery_review_screen.dart';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../services/batch_scan_location.dart';
import '../../services/scan_lookup_service.dart';
import '../../services/bottle_service.dart';
import '../../widgets/common/unregistered_qr_dialog.dart';
import '../../widgets/common/bottle_scanner_view.dart';
import '../../widgets/common/rider_scan_card.dart';
import '../../widgets/common/scan_jump_dialog.dart';

import '../../models/account.dart';
import '../../models/order_details.dart';
import '../../services/vehicle_bottle_service.dart';
import '../../widgets/common/bottle_condition_dialog.dart';

import 'delivery_confirmation_screen.dart';

class DeliveryScanScreen extends StatefulWidget {
  final Account account;
  final OrderDetails order;
  final int? accountCustomerId;
  final RiderService? riderService;
  final ScanLookupService? lookupService;
  final BatchScanLocation? batchLocation;
  final VehicleBottleService? vehicleService;
  final BottleService? bottleService;
  final MobileScannerController? scannerController;

  const DeliveryScanScreen({
    super.key,
    required this.account,
    required this.order,
    this.accountCustomerId,
    this.riderService,
    this.lookupService,
    this.batchLocation,
    this.vehicleService,
    this.bottleService,
    this.scannerController,
  });

  @override
  State<DeliveryScanScreen> createState() => _DeliveryScanScreenState();
}

class _DeliveryScanScreenState extends State<DeliveryScanScreen> {
  late final MobileScannerController _scannerController =
      widget.scannerController ?? createBottleScannerController();

  final List<_PendingDeliveryBottle> _scannedBottles = [];

  late final _batchLocation = widget.batchLocation ?? BatchScanLocation();
  late final _lookup = widget.lookupService ?? ScanLookupService();
  late final _vehicleService = widget.vehicleService ?? VehicleBottleService();
  String? _scanMessage;
  bool _scanSuccess = true;
  bool _isProcessing = false;
  bool _isNavigating = false;
  bool _camera = true;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _handleScan(BarcodeCapture capture) async {
    if (_isProcessing || _isNavigating || !_camera) return;
    if (_scannedBottles.length >= widget.order.totalQuantity) return;
    if (capture.barcodes.isEmpty) return;

    final value = capture.barcodes.first.rawValue;

    if (value == null || value.trim().isEmpty) return;

    await _processBottle(value.trim());
  }

  Future<void> _processBottle(String bottleNumber) async {
    if (_isProcessing ||
        _isNavigating ||
        _scannedBottles.length >= widget.order.totalQuantity) {
      return;
    }
    if (_scannedBottles.any(
      (b) => b.bottleNumber.toLowerCase() == bottleNumber.toLowerCase(),
    )) {
      return;
    }
    setState(() {
      _isProcessing = true;
      _scanMessage = null;
    });
    try {
      // Start GPS on the first scan while the bottle lookup is in flight.
      // Future.wait observes both errors; later scans reuse the same GPS fix.
      final results = await Future.wait<Object>([
        _lookup.get(widget.account.accId, bottleNumber, 'DELIVERY_SCAN'),
        _batchLocation.get(),
      ]);
      if (!mounted) return;
      final lookup = results.first as ScanLookup;
      final ready = await checkBottleConditionForScan(
        context: context,
        accId: widget.account.accId,
        bottleNumber: bottleNumber,
        requireRecoveryRefill: true,
        initialCondition: lookup.condition,
      );
      if (!mounted) return;
      if (!ready) {
        setState(() {
          _scanSuccess = false;
          _scanMessage = 'Bottle not added';
        });
        await _pauseScanner();
        return;
      }
      if (lookup.vehicle == null) {
        await _vehicleService.verify(
          widget.account.accId,
          bottleNumber,
          'DELIVERY',
        );
      }
      if (!mounted) return;
      // Collect scans first; ask once per previous-status group at confirmation.
      final transition = lookup.transition;
      final position = await _batchLocation.get();
      if (!mounted) return;
      setState(() {
        _scannedBottles.add(
          _PendingDeliveryBottle(
            bottleNumber: bottleNumber,
            latitude: position.latitude,
            longitude: position.longitude,
            accuracy: position.accuracy,
            jumpReason: transition['jumpReason']?.toString(),
            previousScanEventId: transition['previousScanEventId'] as int?,
            bottleTypeId: transition['bottleTypeId'] as int?,
            lookup: lookup,
          ),
        );
        _scanSuccess = true;
        _scanMessage = 'Scanned\n$bottleNumber';
      });
      if (_scannedBottles.length >= widget.order.totalQuantity) {
        await _pauseScanner();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _scanSuccess = false;
          _scanMessage = e.toString().replaceFirst('Exception: ', '');
        });
        await _pauseScanner();
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  bool get _canScanMore =>
      !_isProcessing &&
      !_isNavigating &&
      _scannedBottles.length < widget.order.totalQuantity;

  Future<void> _pauseScanner() async {
    if (mounted) setState(() => _camera = false);
    try {
      await _scannerController.stop();
    } catch (_) {}
  }

  Future<void> _resumeScanner() async {
    if (!mounted || !_canScanMore) return;
    setState(() => _camera = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_camera || !_canScanMore) return;
      await _scannerController.start();
    } catch (_) {
      if (mounted) {
        setState(() {
          _camera = false;
          _scanSuccess = false;
          _scanMessage =
              'Unable to start camera. Check permissions and try again.';
        });
      }
    }
  }

  Future<void> _continueToConfirmation() async {
    if (_isProcessing ||
        _isNavigating ||
        _scannedBottles.isEmpty ||
        _scannedBottles.length > widget.order.totalQuantity) {
      return;
    }

    setState(() {
      _isNavigating = true;
    });

    await _pauseScanner();

    if (!mounted) return;

    try {
      final details = await prepareUnregisteredBatch(
        context: context,
        eventType: 'DELIVERY_SCAN',
        bottleService: widget.bottleService,
        transitions: {
          for (final item in _scannedBottles)
            if (item.lookup?.isNewUnregistered == true)
              item.bottleNumber: item.lookup!.transition,
        },
      );
      if (!mounted) return;
      if (details == null) {
        setState(() => _isNavigating = false);
        await _resumeScanner();
        return;
      }
      for (final item in _scannedBottles) {
        final data = details[item.bottleNumber];
        if (data != null) {
          item.bottleTypeId = data['bottleTypeId'] as int;
          item.bottleOwner = data['bottleOwner'] as String?;
          item.jumpReason = data['jumpReason'] as String?;
        }
      }
      final reasons = await checkBatchScanJumps(
        context: context,
        eventType: 'DELIVERY_SCAN',
        transitions: {
          for (final item in _scannedBottles)
            item.bottleNumber: item.lookup!.transition,
        },
      );
      if (!mounted) return;
      if (reasons == null) {
        setState(() => _isNavigating = false);
        await _resumeScanner();
        return;
      }
      for (final item in _scannedBottles) {
        item.jumpReason = reasons[item.bottleNumber]!['jumpReason'] as String?;
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isNavigating = false;
        _scanSuccess = false;
        _scanMessage = e.toString().replaceFirst('Exception: ', '');
      });
      await _resumeScanner();
      return;
    }

    final scannedBottleData = _scannedBottles.map((item) {
      return <String, dynamic>{
        'bottleNumber': item.bottleNumber,
        'latitude': item.latitude,
        'longitude': item.longitude,
        'accuracy': item.accuracy,
        'jumpReason': item.jumpReason,
        'previousScanEventId': item.previousScanEventId,
        'bottleTypeId': item.bottleTypeId,
        'bottleOwner': item.bottleOwner,
      };
    }).toList();

    if (!mounted) return;
    if (widget.accountCustomerId != null) {
      try {
        final service = widget.riderService ?? RiderService();
        final preview = await service.accountDelivery(
          accId: widget.account.accId,
          customerId: widget.accountCustomerId!,
          bottles: scannedBottleData,
        );
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AccountDeliveryReviewScreen(
              account: widget.account,
              customerId: widget.accountCustomerId!,
              bottles: scannedBottleData,
              preview: preview,
              riderService: service,
            ),
          ),
        );
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _scanSuccess = false;
          _scanMessage = error.toString().replaceFirst('Exception: ', '');
        });
      }
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DeliveryConfirmationScreen(
            account: widget.account,
            order: widget.order,
            scannedBottles: scannedBottleData,
          ),
        ),
      );
    }

    if (!mounted) return;

    setState(() {
      _isNavigating = false;
    });

    if (_canScanMore) {
      await _resumeScanner();
    }
  }

  Future<void> _handleBack() async {
    if (_isProcessing || _isNavigating) return;

    if (_scannedBottles.isEmpty) {
      if (mounted) Navigator.pop(context);
      return;
    }

    setState(() => _isProcessing = true);
    final discard = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Discard Scanned Bottles?'),
        content: Text(
          '${_scannedBottles.length} bottle'
          '${_scannedBottles.length == 1 ? '' : 's'} '
          'have been scanned but not saved.\n\n'
          'Leaving this screen will discard these temporary scans.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Stay'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );

    if (mounted) setState(() => _isProcessing = false);
    if (discard == true && mounted) {
      _scannedBottles.clear();
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final required = widget.order.totalQuantity;
    final scanned = _scannedBottles.length;
    final completed = scanned;
    final remaining = (required - completed).clamp(0, required);
    final busy = _isProcessing || _isNavigating;
    final canConfirm = scanned > 0 && !busy;

    return PopScope(
      canPop: !busy && _scannedBottles.isEmpty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || busy) return;
        await _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.accountCustomerId != null
                ? 'Scan account delivery'
                : 'Delivery #${widget.order.orderId}',
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: busy ? null : _handleBack,
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RiderScanCard(
                  children: [
                    Text(
                      widget.accountCustomerId != null
                          ? 'Account delivery'
                          : 'Order #${widget.order.orderId}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.order.customerName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    ...widget.order.items.map(
                      (item) => Text('${item.bottleType} × ${item.quantity}'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Bottles scanned: $completed / $required',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: required <= 0
                          ? 0
                          : (completed / required).clamp(0.0, 1.0),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      remaining == 0
                          ? 'All bottles scanned'
                          : '$remaining remaining · Partial delivery allowed',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                RiderScanCard(
                  children: [
                    Text(
                      'Scan Bottles',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 320,
                        child: BottleScannerView(
                          controller: _scannerController,
                          onDetect: _handleScan,
                          enabled: !busy && remaining > 0,
                          busy: busy,
                          message: _scanMessage,
                          success: _scanSuccess,
                          paused: !_camera || remaining == 0,
                          pausedTitle: remaining == 0
                              ? 'All bottles scanned'
                              : 'Scanner paused',
                          pausedMessage: !_scanSuccess
                              ? _scanMessage
                              : remaining == 0
                              ? 'Remove a bottle from the list to scan a replacement.'
                              : 'Your scanned bottles are kept. Open the scanner to continue.',
                          onResume: busy || remaining == 0
                              ? null
                              : _resumeScanner,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Point the camera at one bottle QR code at a time.',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Unregistered bottles appear in orange. Finish scanning first, '
                  'then choose their Round/Slim types. Skip reasons are entered '
                  'once per last scan status when you confirm delivery.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),
                PendingBottleList(
                  unregisteredBottles: {
                    for (final item in _scannedBottles)
                      if (item.lookup?.isUnregistered == true ||
                          item.lookup?.isNewUnregistered == true)
                        item.bottleNumber.toLowerCase(),
                  },
                  title: 'Bottles to Deliver',
                  bottles: _scannedBottles.map((b) => b.bottleNumber).toList(),
                  onRemove: busy
                      ? null
                      : (number) => setState(() {
                          _scannedBottles.removeWhere(
                            (b) => b.bottleNumber == number,
                          );
                        }),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: canConfirm ? _continueToConfirmation : null,
            icon: const Icon(Icons.check_circle_outline),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                busy ? 'Please wait...' : 'Confirm Delivery ($scanned)',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingDeliveryBottle {
  final String bottleNumber;
  final double latitude;
  final double longitude;
  final double accuracy;
  String? jumpReason;
  final int? previousScanEventId;
  int? bottleTypeId;
  String? bottleOwner;
  final ScanLookup? lookup;

  _PendingDeliveryBottle({
    required this.bottleNumber,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    this.jumpReason,
    this.previousScanEventId,
    this.bottleTypeId,
    this.lookup,
  });
}
