import 'package:flutter/material.dart';

/// A name typed by the user (an added fee or loan). Follows [text] when it
/// changes from outside, as when a line above is removed.
class LabelField extends StatefulWidget {
  const LabelField({
    super.key,
    required this.text,
    required this.onChanged,
    this.hint,
  });

  final String text;
  final ValueChanged<String> onChanged;
  final String? hint;

  @override
  State<LabelField> createState() => _LabelFieldState();
}

class _LabelFieldState extends State<LabelField> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(LabelField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.text) _controller.text = widget.text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    style: Theme.of(context).textTheme.bodyLarge,
    decoration: InputDecoration(isDense: true, hintText: widget.hint),
    onChanged: widget.onChanged,
  );
}
