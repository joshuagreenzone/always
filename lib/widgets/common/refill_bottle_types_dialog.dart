import 'package:flutter/material.dart';

import '../../models/bottle_type.dart';
import '../../theme/app_colors.dart';

class RefillBottleTypesDialog extends StatefulWidget {
  final List<String> bottleNumbers;
  final List<BottleType> bottleTypes;
  final String subtitle;
  final String continueLabel;

  const RefillBottleTypesDialog({
    super.key,
    required this.bottleNumbers,
    required this.bottleTypes,
    this.subtitle = 'Prepare unregistered bottles for refill',
    this.continueLabel = 'Register and save refill',
  });

  @override
  State<RefillBottleTypesDialog> createState() =>
      _RefillBottleTypesDialogState();
}

class _RefillBottleTypesDialogState extends State<RefillBottleTypesDialog> {
  BottleType? _selectedType;
  final Map<String, BottleType> _assignments = {};

  bool get _allSelected =>
      widget.bottleNumbers.isNotEmpty &&
      widget.bottleNumbers.every(
        (number) =>
            _assignments[number]?.bottleTypeId == _selectedType?.bottleTypeId,
      );
  bool get _complete =>
      widget.bottleNumbers.isNotEmpty &&
      _assignments.length == widget.bottleNumbers.length;

  void _toggleAll() => setState(() {
    if (_allSelected) {
      _assignments.removeWhere(
        (_, type) => type.bottleTypeId == _selectedType!.bottleTypeId,
      );
    } else {
      for (final number in widget.bottleNumbers) {
        _assignments[number] = _selectedType!;
      }
    }
  });

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 650;
    final padding = compact ? 16.0 : 20.0;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      backgroundColor: Colors.white,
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
            Padding(
              padding: EdgeInsets.fromLTRB(padding, padding, padding, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!compact) ...[
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE9F4FA),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.water_drop_outlined,
                            color: AppColors.primary,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Text(
                          'Assign bottle types',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 17 : 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                            letterSpacing: -.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 10),
                    Text(
                      widget.subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_assignments.length} of ${widget.bottleNumbers.length} bottles assigned',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Icon(
                        _complete
                            ? Icons.check_circle_rounded
                            : Icons.pending_outlined,
                        size: 18,
                        color: _complete
                            ? AppColors.success
                            : AppColors.textDisabled,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: widget.bottleNumbers.isEmpty
                          ? 0
                          : _assignments.length / widget.bottleNumbers.length,
                      minHeight: 5,
                      backgroundColor: AppColors.background,
                      color: _complete ? AppColors.success : AppColors.accent,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.divider),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CHOOSE A TYPE',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (widget.bottleTypes.isEmpty)
                      const Text(
                        'No bottle types are available. Add a bottle type to continue.',
                      ),
                    LayoutBuilder(
                      builder: (context, constraints) => Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: widget.bottleTypes.map((type) {
                          final selected =
                              _selectedType?.bottleTypeId == type.bottleTypeId;
                          final count = _assignments.values
                              .where(
                                (value) =>
                                    value.bottleTypeId == type.bottleTypeId,
                              )
                              .length;
                          return ChoiceChip(
                            showCheckmark: false,
                            selected: selected,
                            onSelected: (_) =>
                                setState(() => _selectedType = type),
                            selectedColor: const Color(0xFFE9F5FB),
                            backgroundColor: AppColors.surface,
                            surfaceTintColor: Colors.transparent,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                            labelPadding: EdgeInsets.zero,
                            side: BorderSide(
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.border,
                              width: selected ? 1.5 : 1,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            label: SizedBox(
                              width: (constraints.maxWidth - 10) / 2 - 28,
                              child: Column(
                                children: [
                                  if (!compact) ...[
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Icon(
                                        selected
                                            ? Icons.check_circle_rounded
                                            : Icons.circle_outlined,
                                        color: selected
                                            ? AppColors.primary
                                            : AppColors.border,
                                        size: 18,
                                      ),
                                    ),
                                    SizedBox(height: compact ? 2 : 6),
                                    SizedBox(
                                      width: 44,
                                      height: compact ? 40 : 52,
                                      child: CustomPaint(
                                        painter: _BottlePainter(
                                          slim: type.bottleType
                                              .toLowerCase()
                                              .contains('slim'),
                                          selected: selected,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                  Text(
                                    type.bottleType,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.primaryDark,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '$count assigned',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: selected
                                          ? AppColors.primary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (_selectedType == null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 22,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Column(
                          children: [
                            Icon(
                              Icons.touch_app_outlined,
                              color: AppColors.primaryLight,
                              size: 26,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Select a type above',
                              style: TextStyle(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Then select the bottles that match.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'MATCHING BOTTLES',
                              style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _toggleAll,
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              minimumSize: const Size(0, 40),
                            ),
                            child: Text(
                              _allSelected ? 'Clear selection' : 'Select all',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Tick bottles for ${_selectedType!.bottleType}. Switch types to assign another group.',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      ...widget.bottleNumbers.map((number) {
                        final assigned = _assignments[number];
                        final selected =
                            assigned?.bottleTypeId ==
                            _selectedType!.bottleTypeId;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFFEFF8FC)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? const Color(0xFFB9DCEB)
                                  : AppColors.border,
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            clipBehavior: Clip.antiAlias,
                            child: CheckboxListTile(
                              key: ValueKey('refill-type-$number'),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 2,
                              ),
                              activeColor: AppColors.primary,
                              checkboxShape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Tooltip(
                                message: number,
                                child: Text(
                                  number,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              subtitle: Text(
                                assigned?.bottleType ?? 'Not assigned',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: assigned == null
                                      ? const Color(0xFFAD7019)
                                      : AppColors.primary,
                                ),
                              ),
                              value: selected,
                              onChanged: (checked) => setState(() {
                                if (checked == true) {
                                  _assignments[number] = _selectedType!;
                                } else {
                                  _assignments.remove(number);
                                }
                              }),
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(padding, 12, padding, 8),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.divider)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 50),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    onPressed: _complete
                        ? () => Navigator.pop(
                            context,
                            Map<String, BottleType>.from(_assignments),
                          )
                        : null,
                    child: Text(
                      widget.continueLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Back to scanning',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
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

class _BottlePainter extends CustomPainter {
  final bool slim;
  final bool selected;
  const _BottlePainter({required this.slim, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 44, size.height / 56);
    final color = selected ? AppColors.primary : AppColors.primaryLight;
    final body = Path()
      ..moveTo(17, 9)
      ..lineTo(27, 9)
      ..lineTo(27, 15)
      ..cubicTo(27, 19, slim ? 34 : 40, 19, slim ? 34 : 40, 27)
      ..lineTo(slim ? 34 : 40, 47)
      ..quadraticBezierTo(slim ? 34 : 40, 53, slim ? 28 : 34, 53)
      ..lineTo(slim ? 16 : 10, 53)
      ..quadraticBezierTo(slim ? 10 : 4, 53, slim ? 10 : 4, 47)
      ..lineTo(slim ? 10 : 4, 27)
      ..cubicTo(slim ? 10 : 4, 19, 17, 19, 17, 15)
      ..close();
    canvas.drawPath(body, Paint()..color = color.withValues(alpha: .08));
    canvas.drawPath(
      body,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(15, 3, 14, 6),
        const Radius.circular(2),
      ),
      Paint()..color = color,
    );
    final rib = Paint()
      ..color = color.withValues(alpha: .45)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (final y in [30.0, 36.0, 42.0]) {
      canvas.drawLine(
        Offset(slim ? 15 : 10, y),
        Offset(slim ? 29 : 34, y),
        rib,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BottlePainter oldDelegate) =>
      slim != oldDelegate.slim || selected != oldDelegate.selected;
}
