// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../models/account.dart';
import '../../models/bottle_type.dart';
import '../../services/api_service.dart';
import '../../services/bottle_condition_service.dart';
import '../../services/bottle_service.dart';
import '../../services/scan_lookup_service.dart';
import '../../widgets/common/bottle_scanner_view.dart';

class BottleStateScanScreen extends StatefulWidget {
  const BottleStateScanScreen({super.key, required this.account});
  final Account account;
  @override
  State<BottleStateScanScreen> createState() => _BottleStateScanScreenState();
}

class _BottleStateScanScreenState extends State<BottleStateScanScreen> {
  final MobileScannerController _camera = createBottleScannerController();
  final _note = TextEditingController();
  final _lookup = ScanLookupService();
  final _conditions = BottleConditionService();
  String _state = 'DAMAGED';
  bool _scanning = false;
  bool _busy = false;
  String? _message;
  final List<String> _results = [];
  @override
  void dispose() {
    _camera.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _scan(String raw) async {
    final number = raw.trim();
    if (!_scanning || _busy || number.isEmpty) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final lookup = await _lookup.get(
        widget.account.accId,
        number,
        'REFILL_SCAN',
      );
      if (!mounted) return;
      if (lookup.condition.bottleId == 0) {
        final types = await BottleService().getBottleTypes();
        if (!mounted) return;
        final selection = await showDialog<Map<String, dynamic>>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => _RegistrationDialog(types: types, number: number),
        );
        if (selection == null) throw Exception('Registration cancelled.');
        final response = await ApiService().dio.post(
          'api/bottles/register_state_bottle.php',
          data: {
            'accId': widget.account.accId,
            'bottleNumber': number,
            'bottleTypeId': selection['type'],
            'owner': selection['owner'],
            'condition': _state,
            'note': _note.text.trim(),
          },
        );
        if (response.data['success'] != true) {
          throw Exception(response.data['message'] ?? 'Registration failed.');
        }
      } else if (lookup.condition.condition != _state) {
        await _conditions.updateCondition(
          accId: widget.account.accId,
          bottle: lookup.condition,
          condition: _state,
          note: _note.text.trim(),
        );
      }
      if (!mounted) return;
      setState(() {
        _message = '$number: $_state';
        _results.insert(0, _message!);
        _scanning = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = e is DioException
            ? (e.response?.data is Map
                  ? (e.response!.data['message']?.toString() ??
                        'Unable to save bottle.')
                  : 'Unable to connect to the server.')
            : e.toString().replaceFirst('Exception: ', '');
        _scanning = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F6F9),
    appBar: AppBar(title: const Text('Scan bottle condition')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Choose the state before scanning',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF075578),
          ),
        ),
        const SizedBox(height: 12),
        RadioListTile<String>(
          title: const Text('Damaged'),
          subtitle: const Text('Still usable'),
          value: 'DAMAGED',
          groupValue: _state,
          onChanged: _scanning || _busy
              ? null
              : (v) => setState(() => _state = v!),
        ),
        RadioListTile<String>(
          title: const Text('Retired'),
          subtitle: const Text('Unusable'),
          value: 'RETIRED',
          groupValue: _state,
          onChanged: _scanning || _busy
              ? null
              : (v) => setState(() => _state = v!),
        ),
        TextField(
          controller: _note,
          enabled: !_scanning && !_busy,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Reason for state change (required)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        if (_scanning)
          SizedBox(
            height: 260,
            child: BottleScannerView(
              controller: _camera,
              busy: _busy,
              enabled: !_busy,
              message: _message,
              success: false,
              onDetect: (capture) async {
                if (capture.barcodes.isNotEmpty &&
                    capture.barcodes.first.rawValue != null) {
                  await _scan(capture.barcodes.first.rawValue!);
                }
              },
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy
              ? null
              : () {
                  if (_note.text.trim().isEmpty) {
                    setState(
                      () => _message = 'Enter a reason before scanning.',
                    );
                    return;
                  }
                  setState(() {
                    _scanning = !_scanning;
                    _message = null;
                  });
                },
          icon: Icon(_scanning ? Icons.stop : Icons.qr_code_scanner),
          label: Text(_scanning ? 'Stop scanning' : 'Scan bottle'),
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_message!),
          ),
        const Text(
          'Each successful scan is saved immediately. Scan again for the next bottle.',
          style: TextStyle(color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 16),
        for (final result in _results)
          Card(
            child: ListTile(
              leading: const Icon(Icons.check_circle, color: Color(0xFF059669)),
              title: Text(result),
            ),
          ),
      ],
    ),
  );
}

class _RegistrationDialog extends StatefulWidget {
  const _RegistrationDialog({required this.types, required this.number});
  final List<BottleType> types;
  final String number;
  @override
  State<_RegistrationDialog> createState() => _RegistrationDialogState();
}

class _RegistrationDialogState extends State<_RegistrationDialog> {
  int? type;
  String? owner;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Register bottle first'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Bottle ${widget.number} is not registered. Choose its type and owner.',
        ),
        DropdownButtonFormField<int>(
          initialValue: type,
          decoration: const InputDecoration(labelText: 'Bottle type'),
          items: widget.types
              .map(
                (t) => DropdownMenuItem(
                  value: t.bottleTypeId,
                  child: Text(t.bottleType),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() => type = v),
        ),
        DropdownButtonFormField<String>(
          initialValue: owner,
          decoration: const InputDecoration(labelText: 'Owner'),
          items: const [
            DropdownMenuItem(value: 'COMPANY', child: Text('Company')),
            DropdownMenuItem(value: 'CUSTOMER', child: Text('Customer')),
          ],
          onChanged: (v) => setState(() => owner = v),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: type == null || owner == null
            ? null
            : () => Navigator.pop(context, {'type': type, 'owner': owner}),
        child: const Text('Register and update'),
      ),
    ],
  );
}
