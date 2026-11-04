import 'package:flutter/material.dart';

class BottleOwnersDialog extends StatefulWidget {
  final List<String> bottleNumbers;
  const BottleOwnersDialog({super.key, required this.bottleNumbers});

  @override
  State<BottleOwnersDialog> createState() => _BottleOwnersDialogState();
}

class _BottleOwnersDialogState extends State<BottleOwnersDialog> {
  final Map<String, String> _owners = {};

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Choose bottle ownership'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Choose Company or Customer for every unregistered bottle.',
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final owner in ['COMPANY', 'CUSTOMER'])
                TextButton(
                  onPressed: () => setState(() {
                    for (final number in widget.bottleNumbers) {
                      _owners[number] = owner;
                    }
                  }),
                  child: Text(
                    owner == 'COMPANY' ? 'All Company' : 'All Customer',
                  ),
                ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final number in widget.bottleNumbers)
                    DropdownButtonFormField<String>(
                      key: ValueKey('$number-${_owners[number]}'),
                      initialValue: _owners[number],
                      decoration: InputDecoration(labelText: number),
                      hint: const Text('Select owner'),
                      items: const [
                        DropdownMenuItem(
                          value: 'COMPANY',
                          child: Text('Company bottle'),
                        ),
                        DropdownMenuItem(
                          value: 'CUSTOMER',
                          child: Text('Customer bottle'),
                        ),
                      ],
                      onChanged: (owner) => setState(() {
                        if (owner != null) _owners[number] = owner;
                      }),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back to scanning'),
      ),
      FilledButton(
        onPressed: _owners.length == widget.bottleNumbers.length
            ? () => Navigator.pop(context, Map<String, String>.from(_owners))
            : null,
        child: const Text('Continue to skip-scan reason'),
      ),
    ],
  );
}
