import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/rider_service.dart';
import '../../widgets/order_receipt.dart';

class ReceiptAcknowledgementScreen extends StatefulWidget {
  final String riderName;
  final int accId;
  final int orderId;
  final int bottleCount;
  final bool pickup;
  final bool acknowledgementRequired;
  const ReceiptAcknowledgementScreen({
    super.key,
    required this.accId,
    this.riderName = 'Unknown rider',
    required this.orderId,
    required this.bottleCount,
    required this.pickup,
    this.acknowledgementRequired = true,
  });
  @override
  State<ReceiptAcknowledgementScreen> createState() =>
      _ReceiptAcknowledgementScreenState();
}

class _ReceiptAcknowledgementScreenState
    extends State<ReceiptAcknowledgementScreen> {
  final _name = TextEditingController();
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
      final receipt = widget.orderId == 0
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
    final r = _receipt;
    return Scaffold(
      backgroundColor: const Color(0xFFEEF4F6),
      appBar: AppBar(
        title: Text(
          widget.acknowledgementRequired ? 'Acknowledgement' : 'Receipt',
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (r != null)
                    OutlinedButton.icon(
                      onPressed: _showReceipt,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('View receipt'),
                    ),
                  if (widget.acknowledgementRequired) ...[
                    const SizedBox(height: 24),
                    Text(
                      _acknowledgementText,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _name,
                      onChanged: (_) => setState(() {}),
                      maxLength: 100,
                      decoration: const InputDecoration(
                        labelText: 'Receiver name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const Text('Receiver signature'),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _openSignature,
                      icon: const Icon(Icons.draw_outlined),
                      label: Text(
                        _strokes.isEmpty ? 'Add signature' : 'Edit signature',
                      ),
                    ),
                    if (_strokes.isNotEmpty)
                      SizedBox(
                        height: 120,
                        child: CustomPaint(
                          painter: _SignaturePainter(_strokes),
                        ),
                      ),
                    if (_validation != null)
                      Text(
                        _validation!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0C4058),
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: _submit,
                      child: const Text('Use signed acknowledgement'),
                    ),
                    const Text(
                      'The signature is saved when the delivery or pickup is confirmed.',
                    ),
                  ],
                ],
              ),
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
