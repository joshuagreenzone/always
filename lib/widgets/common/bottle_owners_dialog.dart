import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

class BottleOwnersDialog extends StatefulWidget {
  final List<String> bottleNumbers;
  const BottleOwnersDialog({super.key, required this.bottleNumbers});

  @override
  State<BottleOwnersDialog> createState() => _BottleOwnersDialogState();
}

class _BottleOwnersDialogState extends State<BottleOwnersDialog> {
  final Map<String, String> _owners = {};

  void _assignAll(String owner) => setState(() {
    for (final number in widget.bottleNumbers) {
      _owners[number] = owner;
    }
  });

  Widget _ownerOption(String number, String owner) {
    final selected = _owners[number] == owner;
    final company = owner == 'COMPANY';
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.primary : AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _owners[number] = owner),
          child: Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected
                      ? Icons.check_circle
                      : (company
                            ? Icons.business_outlined
                            : Icons.person_outline),
                  color: selected ? Colors.white : AppColors.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  company ? 'Company' : 'Customer',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final complete =
        widget.bottleNumbers.isNotEmpty &&
        widget.bottleNumbers.every(_owners.containsKey);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: AppColors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * .88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.water_drop_outlined,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Choose bottle ownership',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Who owns these bottles? Choose an owner for each one.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Apply to all bottles',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final owner in ['COMPANY', 'CUSTOMER'])
                          ActionChip(
                            avatar: Icon(
                              owner == 'COMPANY'
                                  ? Icons.business_outlined
                                  : Icons.person_outline,
                            ),
                            label: Text(
                              owner == 'COMPANY'
                                  ? 'All Company'
                                  : 'All Customer',
                            ),
                            onPressed: () => _assignAll(owner),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '${_owners.length} of ${widget.bottleNumbers.length} assigned',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: complete
                            ? AppColors.success
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final number in widget.bottleNumbers)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bottle $number',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 12),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final options = [
                                    for (final owner in ['COMPANY', 'CUSTOMER'])
                                      _ownerOption(number, owner),
                                  ];
                                  if (constraints.maxWidth < 260 ||
                                      MediaQuery.textScalerOf(context)
                                              .scale(14) >
                                          20) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        options.first,
                                        const SizedBox(height: 8),
                                        options.last,
                                      ],
                                    );
                                  }
                                  return Row(
                                    children: [
                                      Expanded(child: options.first),
                                      const SizedBox(width: 10),
                                      Expanded(child: options.last),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: complete
                        ? () => Navigator.pop(
                            context,
                            Map<String, String>.from(_owners),
                          )
                        : null,
                    child: const Text('Continue', textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to scanning'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
