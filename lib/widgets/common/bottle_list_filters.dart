import 'package:flutter/material.dart';

class BottleListFilters extends StatelessWidget {
  const BottleListFilters({
    super.key,
    required this.types,
    required this.type,
    required this.date,
    required this.onTypeChanged,
    required this.onDateChanged,
    this.dateLabel = 'Date',
  });
  final Iterable<String> types;
  final String? type;
  final DateTime? date;
  final ValueChanged<String?> onTypeChanged;
  final ValueChanged<DateTime?> onDateChanged;
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    final options =
        types.where((value) => value.trim().isNotEmpty).toSet().toList()
          ..sort();
    final active = (type != null ? 1 : 0) + (date != null ? 1 : 0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF087DA9),
                side: const BorderSide(color: Color(0xFFC8DFE9)),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.tune_rounded, size: 20),
              label: Text(
                active == 0
                    ? 'Filter by bottle type and $dateLabel'
                    : 'Filters ($active active)',
                overflow: TextOverflow.ellipsis,
              ),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (sheetContext) => _FilterSheet(
                  options: options,
                  type: type,
                  date: date,
                  dateLabel: dateLabel,
                  onTypeChanged: onTypeChanged,
                  onDateChanged: onDateChanged,
                ),
              ),
            ),
          ),
          if (active > 0)
            TextButton(
              onPressed: () {
                onTypeChanged(null);
                onDateChanged(null);
              },
              child: const Text('Clear'),
            ),
        ],
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.options,
    required this.type,
    required this.date,
    required this.dateLabel,
    required this.onTypeChanged,
    required this.onDateChanged,
  });
  final List<String> options;
  final String? type;
  final DateTime? date;
  final String dateLabel;
  final ValueChanged<String?> onTypeChanged;
  final ValueChanged<DateTime?> onDateChanged;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? type = widget.type;
  late DateTime? date = widget.date;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Filter list',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            initialValue: widget.options.contains(type) ? type : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Bottle type',
              prefixIcon: Icon(Icons.water_drop_outlined),
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<String>(
                value: null,
                child: Text('All bottle types'),
              ),
              ...widget.options.map(
                (value) => DropdownMenuItem(
                  value: value,
                  child: Text(value, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: (value) => setState(() => type = value),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(
              date == null
                  ? 'All ${widget.dateLabel.toLowerCase()}s'
                  : MaterialLocalizations.of(context).formatMediumDate(date!),
            ),
            onPressed: () async {
              final now = DateTime.now();
              final result = await showDatePicker(
                context: context,
                initialDate: date ?? now,
                firstDate: DateTime(2000),
                lastDate: DateTime(now.year + 5),
              );
              if (result != null && mounted) setState(() => date = result);
            },
          ),
          if (date != null)
            TextButton(
              onPressed: () => setState(() => date = null),
              child: const Text('Clear date'),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () {
              widget.onTypeChanged(type);
              widget.onDateChanged(date);
              Navigator.pop(context);
            },
            child: const Text('Apply filters'),
          ),
          TextButton(
            onPressed: () {
              widget.onTypeChanged(null);
              widget.onDateChanged(null);
              Navigator.pop(context);
            },
            child: const Text('Reset filters'),
          ),
        ],
      ),
    ),
  );
}
