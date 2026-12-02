import 'package:material_ui/material_ui.dart';

import '../services/api.dart';
import '../theme.dart';
import '../utils/feedback.dart';
import '../utils/format.dart';
import 'section.dart';

/// Opens a bottom sheet with a form. [onSubmit] sends it to the API.
/// On success the sheet closes, shows the API's message and returns true.
/// On failure the error is shown inside the sheet.
Future<bool?> showFormSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<Widget> fields,
  required String submitLabel,
  required Future<dynamic> Function() onSubmit,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FormSheet(
      title: title,
      subtitle: subtitle,
      fields: fields,
      submitLabel: submitLabel,
      onSubmit: onSubmit,
    ),
  );
}

class _FormSheet extends StatefulWidget {
  const _FormSheet({
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.submitLabel,
    required this.onSubmit,
  });

  final String title;
  final String? subtitle;
  final List<Widget> fields;
  final String submitLabel;
  final Future<dynamic> Function() onSubmit;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.onSubmit();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      final message = result is Map ? result['message'] : null;
      if (message is String) showMessage(messenger, message);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Move up when the keyboard opens.
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            if (widget.subtitle != null) ...[
              const SizedBox(height: 4),
              Text(widget.subtitle!, style: const TextStyle(color: AppColors.muted)),
            ],
            const SizedBox(height: 20),
            if (_error != null) ...[ErrorBox(_error!), const SizedBox(height: 16)],
            for (final field in widget.fields) Padding(padding: const EdgeInsets.only(bottom: 14), child: field),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(widget.submitLabel),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- form fields
// Each field writes its value into a plain map, which is sent to the API as JSON.

String? _required(String? value) => (value == null || value.trim().isEmpty) ? 'Required' : null;

Widget textField(
  Map<String, dynamic> form,
  String key,
  String label, {
  bool required = false,
  IconData? icon,
  TextInputType? keyboard,
  bool password = false, // hides the text, keeps spaces, needs 8+ characters
}) {
  return TextFormField(
    initialValue: form[key]?.toString(),
    keyboardType: keyboard,
    obscureText: password,
    decoration: InputDecoration(
      labelText: required ? label : '$label (optional)',
      prefixIcon: icon == null ? null : Icon(icon),
    ),
    onChanged: (value) => form[key] = password ? value : value.trim(),
    validator: password
        ? (value) => (value ?? '').length < 8 ? 'At least 8 characters' : null
        : (required ? _required : null),
  );
}

Widget dropdownField<T>(
  Map<String, dynamic> form,
  String key,
  String label,
  Map<T, String> options, {
  bool required = true,
  IconData? icon,
}) {
  return DropdownButtonFormField<T>(
    initialValue: form[key] as T?,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, prefixIcon: icon == null ? null : Icon(icon)),
    items: [
      for (final option in options.entries)
        DropdownMenuItem(value: option.key, child: Text(option.value, overflow: TextOverflow.ellipsis)),
    ],
    onChanged: (value) => form[key] = value,
    validator: required ? (value) => value == null ? 'Required' : null : null,
  );
}

/// Pick a date, then a time. Saves "2026-11-27T14:30:00" into the form.
Widget dateTimeField(Map<String, dynamic> form, String key, String label) {
  return FormField<DateTime>(
    validator: (value) => value == null ? 'Required' : null,
    builder: (state) => InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final context = state.context;
        final now = DateTime.now();
        final start = state.value ?? now.add(const Duration(hours: 1));

        final date = await showDatePicker(
          context: context,
          initialDate: start,
          firstDate: DateTime(now.year, now.month, now.day),
          lastDate: now.add(const Duration(days: 365)),
        );
        if (date == null || !context.mounted) return;

        final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(start));
        if (time == null || !context.mounted) return;

        final value = DateTime(date.year, date.month, date.day, time.hour, time.minute);
        form[key] = toApiDate(value);
        state.didChange(value);
      },
      child: InputDecorator(
        isEmpty: state.value == null,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.event_outlined),
          errorText: state.errorText,
        ),
        child: Text(state.value == null ? '' : formatDateTime(state.value)),
      ),
    ),
  );
}
