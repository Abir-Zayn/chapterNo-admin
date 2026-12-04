// FTextField bound to a cubit string without resetting the cursor or IME
// composing region (Avro/Bangla input) on every rebuild: the controller is
// only overwritten when the external text actually differs.
import 'imports/mcq_synced_text_field_imports.dart';

class McqSyncedTextField extends StatefulWidget {
  const McqSyncedTextField({
    super.key,
    required this.text,
    required this.onChanged,
    this.hint,
    this.maxLines = 1,
    this.keyboardType,
    this.enabled = true,
  });

  final String text;
  final ValueChanged<String> onChanged;
  final String? hint;
  final int? maxLines;
  final TextInputType? keyboardType;
  final bool enabled;

  @override
  State<McqSyncedTextField> createState() => _McqSyncedTextFieldState();
}

class _McqSyncedTextFieldState extends State<McqSyncedTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );

  @override
  void didUpdateWidget(McqSyncedTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // External change (reset, reorder, helper fill): adopt it, cursor at end.
    if (widget.text != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.text,
        selection: TextSelection.collapsed(offset: widget.text.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FTextField(
      control: FTextFieldControl.managed(
        controller: _controller,
        onChange: (value) {
          if (value.text != widget.text) widget.onChanged(value.text);
        },
      ),
      hint: widget.hint,
      maxLines: widget.maxLines,
      keyboardType: widget.keyboardType,
      enabled: widget.enabled,
    );
  }
}
