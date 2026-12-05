import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/typography.dart';

/// SureSeat's text field: a label above the box, a hint, an
/// optional helper line, an error (from [validator] or [errorText]) and a
/// character counter when [maxLength] is set. Borders and styles come from
/// the theme's input decoration.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.label,
    required this.hint,
    this.helper,
    this.errorText,
    this.icon,
    this.controller,
    this.keyboardType = TextInputType.text,
    this.obscureText = false,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.textInputAction = TextInputAction.next,
    this.inputFormatters,
    this.suffix,
    this.enabled = true,
    this.maxLines = 1,
    this.maxLength,
    this.initialValue,
    this.autofocus = false,
    this.readOnly = false,
    this.onTap,
    this.textDirection,
    this.autofillHints,
  });

  /// A password field with a show/hide button. Always left to right.
  const AppTextField.password({
    super.key,
    this.label,
    this.hint = '••••••••',
    this.helper,
    this.errorText,
    this.icon = Icons.lock_outline_rounded,
    this.controller,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.textInputAction = TextInputAction.done,
    this.enabled = true,
    this.autofocus = false,
    this.initialValue,
    this.autofillHints = const [AutofillHints.password],
  }) : keyboardType = TextInputType.visiblePassword,
       obscureText = true,
       inputFormatters = null,
       suffix = null,
       maxLines = 1,
       maxLength = null,
       readOnly = false,
       onTap = null,
       textDirection = TextDirection.ltr;

  final String? label;
  final String hint;

  /// A line under the field that explains it (hidden while an error shows).
  final String? helper;

  /// An error set from outside (a server answer); [validator] errors show
  /// in the same place.
  final String? errorText;
  final IconData? icon;
  final TextEditingController? controller;
  final TextInputType keyboardType;
  final bool obscureText;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final FocusNode? focusNode;
  final TextInputAction textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffix;
  final bool enabled;
  final int maxLines;

  /// Limits the length and shows a counter ("12/80").
  final int? maxLength;
  final String? initialValue;
  final bool autofocus;
  final bool readOnly;
  final VoidCallback? onTap;

  /// Left to right for Latin content in an Arabic screen (email, phone,
  /// price); passwords always are. Null follows the screen's direction.
  final TextDirection? textDirection;
  final Iterable<String>? autofillHints;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscured = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);

    Widget? suffix = widget.suffix;
    if (widget.obscureText) {
      suffix = IconButton(
        tooltip: _obscured ? loc.showPassword : loc.hidePassword,
        icon: Icon(
          _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20,
        ),
        onPressed: () => setState(() => _obscured = !_obscured),
      );
    }

    final field = TextFormField(
      controller: widget.controller,
      initialValue: widget.initialValue,
      focusNode: widget.focusNode,
      keyboardType: widget.keyboardType,
      obscureText: widget.obscureText && _obscured,
      textInputAction: widget.textInputAction,
      inputFormatters: widget.inputFormatters,
      enabled: widget.enabled,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      autofocus: widget.autofocus,
      readOnly: widget.readOnly,
      onTap: widget.onTap,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      textDirection: widget.textDirection,
      autofillHints: widget.autofillHints,
      style: AppType.body.copyWith(
        color: widget.enabled ? c.onSurface : c.muted,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: widget.hint,
        helperText: widget.helper,
        helperMaxLines: 3,
        errorText: widget.errorText,
        errorMaxLines: 3,
        fillColor: widget.enabled ? c.surface : c.background,
        prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 20),
        suffixIcon: suffix,
      ),
    );

    if (widget.label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The label is read with the field, not as a separate stop.
        ExcludeSemantics(
          child: Text(
            widget.label!,
            style: AppType.label.copyWith(color: c.onSurface),
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        Semantics(label: widget.label, child: field),
      ],
    );
  }
}

/// A search box: a magnifier, a hint and a clear button once there is text.
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    super.key,
    required this.hint,
    this.onChanged,
    this.onClear,
    this.controller,
  });

  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final TextEditingController? controller;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  late final TextEditingController _ctrl =
      widget.controller ?? TextEditingController();

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onText);
  }

  bool _hasText = false;

  void _onText() {
    final has = _ctrl.text.isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onText);
    if (widget.controller == null) _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TextField(
      controller: _ctrl,
      onChanged: widget.onChanged,
      textInputAction: TextInputAction.search,
      style: AppType.body.copyWith(color: c.onSurface),
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        suffixIcon: _hasText
            ? IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () {
                  _ctrl.clear();
                  widget.onClear?.call();
                  widget.onChanged?.call('');
                },
              )
            : null,
        border: const OutlineInputBorder(
          borderRadius: AppRadius.fullAll,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.fullAll,
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.fullAll,
          borderSide: BorderSide(color: c.primary, width: 2),
        ),
      ),
    );
  }
}
