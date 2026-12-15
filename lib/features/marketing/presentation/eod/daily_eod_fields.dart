import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';

/// The small inputs the Daily EOD form and the Competitor watch are built from. Every field keeps its own controller,
/// seeded from [initial]; the form rebuilds them (a new key) when it fills itself again from the day's data.

InputDecoration eodDecoration(String label, {String? hint, String? suffix, String? prefix, Widget? suffixIcon}) => InputDecoration(
  labelText: label,
  hintText: hint,
  suffixText: suffix,
  prefixText: prefix,
  suffixIcon: suffixIcon,
  isDense: true,
  filled: true,
  fillColor: Colors.white,
  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
  labelStyle: mktText(12.5, color: Mkt.inkSoft),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Mkt.border),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Mkt.border),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Mkt.primary, width: 1.4),
  ),
);

/// Free text (one line, or several with [lines] > 1).
class EodTextField extends StatelessWidget {
  const EodTextField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.hint,
    this.lines = 1,
    this.width,
    this.maxLength,
    this.enabled = true,
  });
  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  final String? hint;
  final int lines;
  final double? width;
  final int? maxLength;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final field = TextFormField(
      initialValue: initial,
      enabled: enabled,
      minLines: lines > 1 ? 2 : 1,
      maxLines: lines,
      maxLength: maxLength,
      style: mktText(13.5),
      decoration: eodDecoration(label, hint: hint).copyWith(counterText: ''),
      onChanged: onChanged,
    );
    return width == null ? field : SizedBox(width: width, child: field);
  }
}

/// A number: whole numbers, or with [decimals] a value like 1500.50. Blank = null ("–").
class EodNumField extends StatelessWidget {
  const EodNumField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.decimals = false,
    this.width = 150,
    this.prefix,
    this.suffix,
    this.hint,
    this.enabled = true,
  });
  final String label;
  final num? initial;
  final ValueChanged<num?> onChanged;
  final bool decimals;
  final double? width;
  final String? prefix, suffix, hint;
  final bool enabled;

  static String show(num? n) {
    if (n == null) return '';
    if (n == n.roundToDouble()) return n.toInt().toString();
    return n.toString();
  }

  @override
  Widget build(BuildContext context) {
    final field = TextFormField(
      initialValue: show(initial),
      enabled: enabled,
      style: mktText(13.5, weight: FontWeight.w600),
      keyboardType: TextInputType.numberWithOptions(decimal: decimals),
      inputFormatters: [
        decimals ? FilteringTextInputFormatter.allow(RegExp(r'^\d{0,9}(\.\d{0,2})?')) : FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: eodDecoration(label, hint: hint ?? '–', prefix: prefix, suffix: suffix),
      onChanged: (v) {
        final t = v.trim();
        if (t.isEmpty) return onChanged(null);
        onChanged(decimals ? double.tryParse(t) : int.tryParse(t));
      },
    );
    return width == null ? field : SizedBox(width: width, child: field);
  }
}

/// A plain number box with no label, for the grids ("Posted today").
class EodGridNum extends StatelessWidget {
  const EodGridNum({super.key, required this.initial, required this.onChanged, this.enabled = true, this.semantic});
  final int? initial;
  final ValueChanged<int?> onChanged;
  final bool enabled;
  final String? semantic;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semantic,
    child: TextFormField(
      initialValue: initial?.toString() ?? '',
      enabled: enabled,
      textAlign: TextAlign.center,
      style: mktText(13.5, weight: FontWeight.w700),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
      decoration: eodDecoration(
        '',
        hint: '–',
      ).copyWith(labelText: null, contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9)),
      onChanged: (v) => onChanged(v.trim().isEmpty ? null : int.tryParse(v.trim())),
    ),
  );
}

/// Yes / No / not said — three small chips.
class EodYesNo extends StatelessWidget {
  const EodYesNo({super.key, required this.label, required this.value, required this.onChanged, this.enabled = true});
  final String label;
  final bool? value;
  final ValueChanged<bool?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: mktText(12, color: Mkt.inkSoft)),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        children: [
          for (final o in const [true, false])
            ChoiceChip(
              label: Text(o ? 'Yes' : 'No'),
              selected: value == o,
              visualDensity: VisualDensity.compact,
              selectedColor: Mkt.primarySoft,
              labelStyle: mktText(12.5, weight: FontWeight.w600, color: value == o ? Mkt.primary : Mkt.ink),
              onSelected: !enabled ? null : (on) => onChanged(on ? o : null),
            ),
        ],
      ),
    ],
  );
}

/// One-of chips (category, type, sentiment, editor status); tapping the chosen one clears it.
class EodChoice extends StatelessWidget {
  const EodChoice({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.labels,
    this.enabled = true,
  });
  final String label;
  final List<String> options;
  final Map<String, String>? labels;
  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (label.isNotEmpty) ...[Text(label, style: mktText(12, color: Mkt.inkSoft)), const SizedBox(height: 4)],
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in options)
            ChoiceChip(
              label: Text(labels?[o] ?? o),
              selected: value == o,
              visualDensity: VisualDensity.compact,
              selectedColor: Mkt.primarySoft,
              labelStyle: mktText(12.5, weight: FontWeight.w600, color: value == o ? Mkt.primary : Mkt.ink),
              onSelected: !enabled ? null : (on) => onChanged(on ? o : ''),
            ),
        ],
      ),
    ],
  );
}

/// A time of day (HH:MM, 24-hour) picked from the clock; blank until picked.
class EodTimeField extends StatelessWidget {
  const EodTimeField({super.key, required this.label, required this.value, required this.onChanged, this.width = 150, this.enabled = true});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final double width;
  final bool enabled;

  static String pretty(String hhmm) {
    final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(hhmm);
    if (m == null) return hhmm;
    return DateFormat('h:mm a').format(DateTime(2000, 1, 1, int.parse(m.group(1)!), int.parse(m.group(2)!)));
  }

  Future<void> _pick(BuildContext context) async {
    final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(value);
    final t = await showTimePicker(
      context: context,
      initialTime: m == null
          ? const TimeOfDay(hour: 9, minute: 30)
          : TimeOfDay(hour: int.parse(m.group(1)!), minute: int.parse(m.group(2)!)),
    );
    if (t != null) onChanged('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? () => _pick(context) : null,
      child: InputDecorator(
        isEmpty: value.isEmpty,
        decoration: eodDecoration(
          label,
          suffixIcon: value.isNotEmpty && enabled
              ? IconButton(tooltip: 'Clear', icon: const Icon(Icons.close, size: 16), onPressed: () => onChanged(''))
              : const Icon(Icons.schedule, size: 17, color: Mkt.inkSoft),
        ),
        child: Text(value.isEmpty ? '' : pretty(value), style: mktText(13.5, weight: FontWeight.w600)),
      ),
    ),
  );
}

/// A day (YYYY-MM-DD) picked from the calendar; blank until picked.
class EodDateField extends StatelessWidget {
  const EodDateField({super.key, required this.label, required this.value, required this.onChanged, this.width = 170, this.enabled = true});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final double width;
  final bool enabled;

  static String pretty(String day) {
    final d = DateTime.tryParse(day);
    return d == null ? day : DateFormat('d MMM yyyy').format(d);
  }

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(value) ?? now,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 2),
    );
    if (d != null) onChanged(DateFormat('yyyy-MM-dd').format(d));
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? () => _pick(context) : null,
      child: InputDecorator(
        isEmpty: value.isEmpty,
        decoration: eodDecoration(
          label,
          suffixIcon: value.isNotEmpty && enabled
              ? IconButton(tooltip: 'Clear', icon: const Icon(Icons.close, size: 16), onPressed: () => onChanged(''))
              : const Icon(Icons.event, size: 17, color: Mkt.inkSoft),
        ),
        child: Text(value.isEmpty ? '' : pretty(value), style: mktText(13.5, weight: FontWeight.w600)),
      ),
    ),
  );
}

/// "from Socials" — where a part of the form was filled from. Still editable.
class EodSourceChip extends StatelessWidget {
  const EodSourceChip(this.source, {super.key});
  final String source;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Filled in from $source — check it and change anything that is wrong.',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: const Color(0xFFE8F4FD), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome, size: 11, color: Mkt.blue),
          const SizedBox(width: 3),
          Text(
            'from $source',
            style: mktText(10.5, weight: FontWeight.w700, color: Mkt.blue),
          ),
        ],
      ),
    ),
  );
}

/// A sub-heading inside a card, with an optional source chip.
class EodSubhead extends StatelessWidget {
  const EodSubhead(this.text, {super.key, this.source, this.trailing});
  final String text;
  final String? source;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          text,
          style: mktText(13, weight: FontWeight.w800, color: Mkt.primary),
        ),
        if (source != null && source!.isNotEmpty) EodSourceChip(source!),
        ?trailing,
      ],
    ),
  );
}

/// A part that opens and closes (the Competitor watch's sections).
class EodFold extends StatefulWidget {
  const EodFold({super.key, required this.title, required this.child, this.initiallyOpen = false, this.summary});
  final String title;
  final String? summary;
  final Widget child;
  final bool initiallyOpen;

  @override
  State<EodFold> createState() => _EodFoldState();
}

class _EodFoldState extends State<EodFold> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: _open ? Colors.white : const Color(0xFFFBF9F6),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Mkt.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: widget.title,
                          style: mktText(13, weight: FontWeight.w700),
                        ),
                        if ((widget.summary ?? '').isNotEmpty)
                          TextSpan(
                            text: '  ·  ${widget.summary}',
                            style: mktText(12, color: Mkt.inkSoft),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20, color: Mkt.inkSoft),
              ],
            ),
          ),
        ),
        if (_open) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), child: widget.child),
      ],
    ),
  );
}

/// Fields that sit side by side and wrap on a phone.
class EodRow extends StatelessWidget {
  const EodRow(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.end, children: children),
  );
}

/// A field that takes the card's whole width up to [max].
class EodWide extends StatelessWidget {
  const EodWide({super.key, required this.child, this.max = 640});
  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: max),
        child: child,
      ),
    ),
  );
}
