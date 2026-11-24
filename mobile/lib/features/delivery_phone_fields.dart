import 'package:flutter/material.dart';
import '../core/strings.dart';

const _prefix = 'Additional delivery phones: ';
final _number = RegExp(r'^\+?[0-9]{10,15}$');

(String, List<String>) readDeliveryContacts(String instructions) {
  final lines = instructions.split('\n');
  if (!lines.last.startsWith(_prefix)) return (instructions, []);
  final phones = lines.last.substring(_prefix.length).split(', ');
  if (!phones.every(_number.hasMatch)) return (instructions, []);
  return (lines.take(lines.length - 1).join('\n'), phones);
}

String deliveryInstructions(String notes, List<String> numbers) {
  final phones = numbers
      .map((n) => n.replaceAll(RegExp(r'[\s()-]'), ''))
      .where((n) => n.isNotEmpty)
      .toSet();
  return [
    if (notes.isNotEmpty) notes,
    if (phones.isNotEmpty) '$_prefix${phones.join(', ')}',
  ].join('\n');
}

class DeliveryPhoneFields extends StatefulWidget {
  const DeliveryPhoneFields({
    super.key,
    required this.primary,
    required this.primaryReadOnly,
    required this.language,
    required this.onChanged,
    this.initial = const [],
    this.enabled = true,
  });
  final TextEditingController primary;
  final bool primaryReadOnly;
  final String language;
  final List<String> initial;
  final ValueChanged<List<String>> onChanged;
  final bool enabled;
  @override
  State<DeliveryPhoneFields> createState() => _DeliveryPhoneFieldsState();
}

class _DeliveryPhoneFieldsState extends State<DeliveryPhoneFields> {
  late final numbers = [
    for (final s in widget.initial) TextEditingController(text: s),
  ];
  void notify() => widget.onChanged([for (final c in numbers) c.text]);
  @override
  void dispose() {
    for (final c in numbers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final c in [widget.primary, ...numbers])
        Padding(
          key: ObjectKey(c),
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
            controller: c,
            readOnly: c == widget.primary && widget.primaryReadOnly,
            enabled: widget.enabled,
            keyboardType: TextInputType.phone,
            onChanged: (_) => notify(),
            validator: (v) {
              final text = (v ?? '').replaceAll(RegExp(r'[\s()-]'), '');
              if (text.isEmpty && c != widget.primary) return null;
              return _number.hasMatch(text)
                  ? null
                  : tr(widget.language, 'invalidPhone');
            },
            decoration: InputDecoration(
              labelText: tr(
                widget.language,
                c == widget.primary ? 'phone' : 'extraDeliveryPhone',
              ),
              suffixIcon: IconButton(
                icon: Icon(c == widget.primary ? Icons.add : Icons.remove),
                tooltip: tr(
                  widget.language,
                  c == widget.primary ? 'addDeliveryPhone' : 'remove',
                ),
                onPressed: !widget.enabled
                    ? null
                    : () {
                        setState(() {
                          if (c == widget.primary) {
                            numbers.add(TextEditingController());
                          } else {
                            numbers.remove(c);
                            WidgetsBinding.instance.addPostFrameCallback(
                              (_) => c.dispose(),
                            );
                          }
                        });
                        notify();
                      },
              ),
            ),
          ),
        ),
    ],
  );
}
