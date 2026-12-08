import 'dart:convert';

import 'package:intl/intl.dart';

/// Helpers for the stored formatted text (Quill Delta JSON).

/// The ops of a stored body, or the plain text as one op.
List<Map<String, dynamic>> deltaOps(String bodyDelta, String bodyText) {
  if (bodyDelta.isNotEmpty) {
    try {
      final parsed = jsonDecode(bodyDelta);
      if (parsed is List && parsed.isNotEmpty) {
        return parsed.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      }
    } catch (_) {
      // fall through
    }
  }
  final t = bodyText.endsWith('\n') ? bodyText : '$bodyText\n';
  return [
    {'insert': t},
  ];
}

/// Values for the template placeholders.
Map<String, String> templateValues({required String myName, String recipientName = '', DateTime? now}) => {
      '{{date}}': DateFormat('d MMMM yyyy').format(now ?? DateTime.now()),
      '{{my_name}}': myName,
      '{{recipient_name}}': recipientName,
    };

String fillText(String text, Map<String, String> values) {
  var out = text;
  values.forEach((k, v) => out = out.replaceAll(k, v));
  return out;
}

/// The ops with {{placeholders}} filled (inside text inserts only).
List<Map<String, dynamic>> fillOps(List<Map<String, dynamic>> ops, Map<String, String> values) => [
      for (final op in ops)
        if (op['insert'] is String) {...op, 'insert': fillText(op['insert'] as String, values)} else op,
    ];

/// The text a template's placeholders stand for, shown in the editor.
const placeholderHelp = '{{recipient_name}} · {{my_name}} · {{date}}';
