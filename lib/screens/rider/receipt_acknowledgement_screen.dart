import '../../widgets/common/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/rider_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/delivery_checkout_widgets.dart';
import '../../widgets/order_receipt.dart';

class ReceiptAcknowledgementScreen extends StatefulWidget {
  final String riderName;
  final String initialReceiverName;
  final int accId;
  final int orderId;
  final int bottleCount;
  final bool pickup;
  final bool acknowledgementRequired;
  final Map<int, List<String>>? deliveryBottles;
  const ReceiptAcknowledgementScreen({
    super.key,
    required this.accId,
    this.riderName = 'Unknown rider',
    this.initialReceiverName = '',
    required this.orderId,
    required this.bottleCount,
    required this.pickup,
    this.acknowledgementRequired = true,
    this.deliveryBottles,
  });
  @override
  State<ReceiptAcknowledgementScreen> createState() =>
      _ReceiptAcknowledgementScreenState();
}

class _ReceiptAcknowledgementScreenState
    extends State<ReceiptAcknowledgementScreen> {
  late final _name = TextEditingController(
    text: widget.initialReceiverName.trim(),
  );
  final List<List<Offset>> _strokes = [];
  Map<String, dynamic>? _receipt;
  String? _error;
  String? _validation;
  bool _loading = true;
  String get _acknowledgementText {
    final bottles = widget.bottleCount == 1 ? 'bottle' : 'bottles';
    return widget.pickup
        ? 'I acknowledge that the rider picked up ${widget.bottleCount} $bottles from me.'
        : 'I acknowledge receiving ${widget.bottleCount} $bottles from the rider.';
  }

  Future<void> _openSignature() async {
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _SignatureScreen(strokes: _strokes),
      ),
    );
    if (mounted) setState(() {});
  }

  void _showReceipt() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: const Color(0xFFF2F2F2),
          appBar: AppBar(title: const Text('Receipt')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
              child: OrderReceipt(receipt: _receipt!),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final receipt =
          widget.orderId == 0 ||
              (widget.acknowledgementRequired && !widget.pickup)
          ? null
          : await RiderService().getReceipt(
              accId: widget.accId,
              orderId: widget.orderId,
            );
      if (mounted) {
        setState(() {
          _receipt = receipt;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to load receipt. Please retry.';
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final strokes = _strokes.where((s) => s.length > 1).toList();
    double distance = 0;
    for (final stroke in strokes) {
      for (var i = 1; i < stroke.length; i++) {
        distance +=
            (stroke[i].dx - stroke[i - 1].dx).abs() +
            (stroke[i].dy - stroke[i - 1].dy).abs();
      }
    }
    final points = strokes.fold<int>(0, (n, s) => n + s.length);
    if (_name.text.trim().isEmpty || points < 3 || distance < .02) {
      setState(
        () => _validation = 'Enter the receiver name and draw a signature.',
      );
      return;
    }
    if (strokes.length > 200 || points > 12000) {
      setState(
        () => _validation = 'Please clear and redraw a shorter signature.',
      );
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'receiverName': _name.text.trim(),
      'signature': strokes
          .map((s) => s.map((p) => [p.dx, p.dy]).toList())
          .toList(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          widget.acknowledgementRequired ? 'Acknowledgement' : 'Receipt',
        ),
      ),
      bottomNavigationBar: widget.acknowledgementRequired
          ? Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
                minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _submit,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Use signed acknowledgement'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, <String, dynamic>{
                        'skipped': true,
                      }),
                      child: const Text('Skip acknowledgement'),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          if (widget.acknowledgementRequired) ...[
            if (widget.deliveryBottles != null)
              const DeliveryCheckoutProgress(step: 2),
            const SizedBox(height: 12),
            const CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primary,
              child: Icon(
                Icons.fact_check_outlined,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.pickup
                  ? 'Confirm bottle pickup'
                  : 'Confirm bottle receipt',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _acknowledgementText,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
          ],
          if (_loading) const Skeleton(height: 8),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            ),
          if (_receipt != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: OutlinedButton.icon(
                onPressed: _showReceipt,
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('View receipt'),
              ),
            ),
          if (widget.deliveryBottles != null)
            DeliveryCheckoutCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Included in this visit',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in widget.deliveryBottles!.entries)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(bottom: 12),
                      title: Text(
                        'Order #${entry.key} \u00b7 ${entry.value.length} bottles',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final number in entry.value)
                                Chip(label: Text(number)),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          if (widget.acknowledgementRequired)
            DeliveryCheckoutCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Receiver details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Ask the receiver to enter their name and sign.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _name,
                    onChanged: (_) => setState(() => _validation = null),
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Receiver name',
                      prefixIcon: const Icon(Icons.person_outline),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Receiver signature',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _openSignature,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: double.infinity,
                      height: 140,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: _strokes.isEmpty
                          ? const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.draw_outlined,
                                  color: AppColors.primary,
                                  size: 30,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Tap to sign',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            )
                          : CustomPaint(painter: _SignaturePainter(_strokes)),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _openSignature,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(
                        _strokes.isEmpty ? 'Add signature' : 'Edit signature',
                      ),
                    ),
                  ),
                  if (_validation != null)
                    Text(
                      _validation!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  const Text(
                    'The signature is saved when the delivery or pickup is confirmed.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SignatureScreen extends StatefulWidget {
  final List<List<Offset>> strokes;
  const _SignatureScreen({required this.strokes});

  @override
  State<_SignatureScreen> createState() => _SignatureScreenState();
}

class _SignatureScreenState extends State<_SignatureScreen> {
  bool _rotated = false;

  Future<void> _rotate(Orientation orientation) async {
    _rotated = true;
    await SystemChrome.setPreferredOrientations(
      orientation == Orientation.landscape
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
    );
  }

  @override
  void dispose() {
    if (_rotated) SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEEF4F6),
    appBar: AppBar(
      title: const Text('Receiver signature'),
      actions: [
        PopupMenuButton<Orientation>(
          tooltip: 'Signature orientation',
          icon: const Icon(Icons.screen_rotation),
          onSelected: _rotate,
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: Orientation.portrait,
              child: Text('Vertical (portrait)'),
            ),
            PopupMenuItem(
              value: Orientation.landscape,
              child: Text('Horizontal (landscape)'),
            ),
          ],
        ),
      ],
    ),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Sign below. Use the rotate button to choose vertical or horizontal.',
            ),
            const SizedBox(height: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  Offset normalized(Offset point) => Offset(
                    (point.dx / constraints.maxWidth).clamp(0.0, 1.0),
                    (point.dy / constraints.maxHeight).clamp(0.0, 1.0),
                  );
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFC5D9E4)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (details) => setState(() {
                        widget.strokes.add([normalized(details.localPosition)]);
                      }),
                      onPanUpdate: (details) => setState(() {
                        widget.strokes.last.add(
                          normalized(details.localPosition),
                        );
                      }),
                      child: CustomPaint(
                        painter: _SignaturePainter(widget.strokes),
                        size: constraints.biggest,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => widget.strokes.clear()),
                  child: const Text('Clear signature'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done signing'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  _SignaturePainter(this.strokes);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = Colors.black
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final stroke in strokes) {
      for (var i = 1; i < stroke.length; i++) {
        canvas.drawLine(
          Offset(stroke[i - 1].dx * size.width, stroke[i - 1].dy * size.height),
          Offset(stroke[i].dx * size.width, stroke[i].dy * size.height),
          pen,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
