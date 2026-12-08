import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_page_scaffold.dart';

// =============================================================================
// AUTH FIELD
// =============================================================================
// Soft grey capsule with a hairline border that turns ink on focus. The
// TextField fills the whole capsule and is vertically centred, so the tap target
// is the capsule itself and the text never sits at the top of the box.
class AuthField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final FocusNode? focusNode;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  const AuthField({
    super.key,
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.focusNode,
    this.autofillHints,
    this.inputFormatters,
    this.onSubmitted,
    this.enabled = true,
  });

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  late FocusNode _focusNode;
  bool _ownsNode = false;
  late bool _hidden = widget.obscure;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(AuthField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      _focusNode.removeListener(_onFocus);
      if (_ownsNode) _focusNode.dispose();
      _bind();
    }
  }

  void _bind() {
    _ownsNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode(debugLabel: widget.hint);
    _focusNode.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocus);
    if (_ownsNode) _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focusNode.hasFocus;

    return Container(
      height: 58,
      decoration: BoxDecoration(
        color: AuthPalette.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: focused ? AuthPalette.accent : AuthPalette.line,
          width: focused ? 1.4 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            // The gesture fills the capsule so any tap inside it focuses the
            // field, while the TextField keeps its natural height and is
            // centred by the Align. `onTapOutside` is disabled on purpose: its
            // pointer-down unfocus would fight this tap.
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.enabled ? _focusNode.requestFocus : null,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 22, right: 8),
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focusNode,
                    enabled: widget.enabled,
                    obscureText: widget.obscure && _hidden,
                    keyboardType: widget.keyboardType,
                    textInputAction: widget.textInputAction,
                    autofillHints: widget.autofillHints,
                    inputFormatters: widget.inputFormatters,
                    autocorrect: false,
                    enableSuggestions: false,
                    cursorColor: AuthPalette.accent,
                    cursorWidth: 1.8,
                    style: const TextStyle(
                      color: AuthPalette.ink,
                      fontSize: 17,
                      height: 1.2,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.2,
                    ),
                    onSubmitted: widget.onSubmitted,
                    onTapOutside: (_) {},
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: widget.hint,
                      hintStyle: const TextStyle(
                        color: AuthPalette.muted,
                        fontSize: 16,
                        height: 1.2,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.obscure)
            Center(
              child: SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 21,
                    color: AuthPalette.muted,
                  ),
                  tooltip: _hidden ? 'Show PIN' : 'Hide PIN',
                ),
              ),
            ),
          const SizedBox(width: 10),
        ],
      ),
    );
  }
}
