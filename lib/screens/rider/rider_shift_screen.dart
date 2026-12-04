import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/pending_payment_store.dart';
import '../../services/rider_shift_service.dart';

class RiderShiftScreen extends StatefulWidget {
  final int accId;
  final RiderShiftService? service;
  const RiderShiftScreen({super.key, required this.accId, this.service});
  @override
  State<RiderShiftScreen> createState() => _RiderShiftScreenState();
}

class _RiderShiftScreenState extends State<RiderShiftScreen> {
  late final RiderShiftService _service;
  final _cash = TextEditingController(), _note = TextEditingController();
  List<Map<String, dynamic>> _shifts = [];
  Map<String, dynamic>? _preview;
  bool _busy = false;
  String? _message;
  @override
  void initState() {
    super.initState();
    _service = widget.service ?? RiderShiftService();
    _load();
  }

  @override
  void dispose() {
    _cash.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final result = await _service.current(widget.accId);
      if (mounted) {
        setState(
          () => _shifts = (result['shifts'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList(),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _action(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(() => _message = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() => _action(() async {
    await _service.start(widget.accId);
    await _load();
  });
  Future<void> _open(int id) => _action(() async {
    final p = await _service.preview(widget.accId, id);
    if (mounted) {
      setState(() {
        _preview = p;
      });
    }
  });
  Future<void> _submit() => _action(() async {
    if ((await PendingPaymentStore().list(widget.accId)).isNotEmpty) {
      throw Exception('Check pending payments before submitting this shift.');
    }
    final cash = _parseCash(_cash.text);
    if (cash == null) {
      throw Exception(
        'Enter a valid cash amount with up to two decimal places.',
      );
    }
    final shift = Map<String, dynamic>.from(_preview!['shift'] as Map);
    await _service.submit(
      widget.accId,
      int.parse('${shift['ShiftID']}'),
      cash,
      _note.text.trim(),
    );
    _cash.clear();
    _note.clear();
    if (mounted) {
      setState(() {
        _preview = null;
        _message = 'Shift submitted for office review.';
      });
    }
    await _load();
  });
  Widget _field(
    String label,
    TextEditingController controller, {
    bool number = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: controller,
      onChanged: (_) => setState(() {}),
      enabled: !_busy,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.multiline,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
  int? _parseCash(String value) {
    final input = value.trim();
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final whole = int.tryParse(parts[0]);
    if (whole == null || whole > 999999999999) return null;
    return whole * 100 +
        int.parse((parts.length > 1 ? parts[1] : '').padRight(2, '0'));
  }

  Widget _difference(
    String label,
    int? declared,
    int expected, {
    bool cash = false,
  }) {
    if (declared == null) return const SizedBox.shrink();
    final difference = declared - expected;
    final display = cash
        ? '?${(difference.abs() / 100).toStringAsFixed(2)}'
        : '${difference.abs()}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        difference == 0
            ? '$label: matches'
            : '$label: ${difference < 0 ? 'short' : 'over'} by $display',
        style: TextStyle(
          color: difference == 0 ? Colors.green.shade700 : Colors.red.shade700,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _bottleList(Map<String, dynamic> summary) {
    final vehicle = summary['vehicle'] as List;
    final returns = summary['returns'] as List;
    final bottles = [
      for (final bottle in vehicle) (bottle: bottle, location: 'Vehicle'),
      for (final bottle in returns) (bottle: bottle, location: 'Returned'),
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.water_drop_outlined),
        title: const Text('Bottle list'),
        subtitle: Text('${bottles.length} bottles'),
        children: [
          if (bottles.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No bottles to show.'),
            )
          else
            SizedBox(
              height: bottles.length < 4 ? bottles.length * 56.0 : 224,
              child: Scrollbar(
                child: ListView.separated(
                  key: const ValueKey('shift-bottle-list'),
                  primary: false,
                  itemCount: bottles.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = bottles[index];
                    return ListTile(
                      dense: true,
                      title: Text(
                        '${item.bottle['BottleNumber'] ?? 'Unknown bottle'}',
                      ),
                      trailing: Text(item.location),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDateTime(dynamic value) {
    final text = value?.toString() ?? '';
    final date = DateTime.tryParse(text);
    return date == null ? text : DateFormat('MMMM d, y · h:mm a').format(date);
  }

  Widget _activitySummary(Map<String, dynamic> summary) {
    final items = [
      (
        label: 'Recorded cash',
        value: '₱${((summary['cashCents'] as num) / 100).toStringAsFixed(2)}',
        icon: Icons.payments_outlined,
      ),
      (
        label: 'Completed / incomplete deliveries',
        value: '${(summary['completed'] as List).length}',
        icon: Icons.local_shipping_outlined,
      ),
    ];
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recorded activity', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth >= 300
                ? (constraints.maxWidth - 8) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in items)
                  SizedBox(
                    width: width,
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(item.icon, color: theme.colorScheme.primary),
                            const SizedBox(height: 8),
                            Text(item.value, style: theme.textTheme.titleLarge),
                            const SizedBox(height: 4),
                            Text(item.label, style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    final summary = preview == null
        ? null
        : Map<String, dynamic>.from(preview['summary'] as Map);
    return Scaffold(
      appBar: AppBar(title: const Text('Shift reconciliation')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Start your shift before work. When finished, review the recorded activity and submit your handover.',
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_message!),
            ),
          if (preview == null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || _shifts.any((s) => s['EndedAt'] == null)
                  ? null
                  : _start,
              child: const Text('Start shift'),
            ),
            const SizedBox(height: 16),
            if (_shifts.isEmpty) const Text('No shifts recorded yet.'),
            for (final shift in _shifts)
              Card(
                child: ListTile(
                  title: Text(
                    'Shift #${shift['ShiftID']} · ${shift['Status']}',
                  ),
                  subtitle: Text(
                    'Started ${_formatDateTime(shift['StartedAt'])}${shift['ReviewNote'] == null || shift['ReviewNote'] == '' ? '' : '\nOffice note: ${shift['ReviewNote']}'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap:
                      _busy || !['OPEN', 'RETURNED'].contains(shift['Status'])
                      ? null
                      : () => _open(int.parse('${shift['ShiftID']}')),
                ),
              ),
          ] else ...[
            const SizedBox(height: 16),
            Text(
              'Started: ${_formatDateTime((preview['shift'] as Map)['StartedAt'])}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if ((preview['shift'] as Map)['EndedAt'] != null)
              Text('Shift ended: ${_formatDateTime(preview['end'])}'),
            const SizedBox(height: 12),
            _activitySummary(summary!),
            const SizedBox(height: 8),
            _bottleList(summary),
            const SizedBox(height: 20),
            _field('Cash handed over (₱)', _cash, number: true),
            _difference(
              'Cash',
              _parseCash(_cash.text),
              (summary['cashCents'] as num).toInt(),
              cash: true,
            ),
            _field('Reason for differences / note', _note),
            const Text(
              'A reason is required if the cash amount differs. The office will review this handover.',
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Please wait...' : 'Submit for review'),
            ),
            TextButton(
              onPressed: _busy ? null : () => setState(() => _preview = null),
              child: const Text('Back'),
            ),
          ],
        ],
      ),
    );
  }
}
