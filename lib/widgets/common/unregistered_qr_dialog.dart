import 'package:flutter/material.dart';

import '../../models/bottle_type.dart';
import '../../services/bottle_service.dart';
import '../../services/scan_lookup_service.dart';
import 'refill_bottle_types_dialog.dart';
import 'scan_jump_dialog.dart';
import 'bottle_owners_dialog.dart';

Future<Map<String, Map<String, dynamic>>?> prepareUnregisteredBatch({
  required BuildContext context,
  required String eventType,
  required Map<String, Map<String, dynamic>> transitions,
  BottleService? bottleService,
}) async {
  if (transitions.isEmpty) return {};
  final types = await (bottleService ?? BottleService()).getBottleTypes();
  if (!context.mounted) return null;
  final assignments = await showDialog<Map<String, BottleType>>(
    context: context,
    barrierDismissible: false,
    builder: (_) => RefillBottleTypesDialog(
      bottleNumbers: transitions.keys.toList(),
      bottleTypes: types,
      subtitle: 'Choose Round or Slim for unregistered bottles',
      continueLabel: 'Continue to skip-scan reason',
    ),
  );
  if (!context.mounted || assignments == null) return null;
  final owners = await showDialog<Map<String, String>>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        BottleOwnersDialog(bottleNumbers: transitions.keys.toList()),
  );
  if (!context.mounted || owners == null) return null;
  final first = transitions.entries.first;
  final shared = await checkScanJump(
    context: context,
    bottleNumber: first.key,
    eventType: eventType,
    initialTransition: first.value,
    batchBottleCount: transitions.length,
  );
  if (!context.mounted || shared == null) return null;
  return {
    for (final entry in transitions.entries)
      entry.key: {
        ...entry.value,
        'bottleTypeId': assignments[entry.key]!.bottleTypeId,
        'bottleOwner': owners[entry.key],
        'jumpReason': shared['jumpReason'],
      },
  };
}

Future<ScanLookup> lookupBottleForScan(
  BuildContext context,
  ScanLookupService service,
  int accId,
  String number,
  String eventType, {
  BottleService? bottleService,
}) async {
  final lookup = await service.get(accId, number, eventType);
  if (!lookup.isNewUnregistered) return lookup;
  if (!context.mounted) throw Exception('Scan cancelled.');
  final type = await chooseUnregisteredBottleType(
    context,
    number,
    bottleService: bottleService,
  );
  if (type == null) throw Exception('Scan cancelled.');
  return ScanLookup(
    lookup.condition,
    {
      ...lookup.transition,
      'bottleTypeId': type.bottleTypeId,
      'bottleType': type.bottleType,
      'price': type.price,
    },
    vehicle: lookup.vehicle,
    isNewUnregistered: true,
    isUnregistered: true,
  );
}

Future<BottleType?> chooseUnregisteredBottleType(
  BuildContext context,
  String number, {
  BottleService? bottleService,
}) async {
  final types = await (bottleService ?? BottleService()).getBottleTypes();
  if (!context.mounted) throw Exception('Scan cancelled.');
  final type = await showDialog<BottleType>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Choose bottle type'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Text('Unregistered QR: $number'),
        ),
        ...types.map(
          (type) => SimpleDialogOption(
            onPressed: () => Navigator.pop(context, type),
            child: Text(
              '${type.bottleType} · ₱${type.price.toStringAsFixed(2)}',
            ),
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel scan'),
        ),
      ],
    ),
  );
  return type;
}
