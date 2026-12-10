import "package:flutter/material.dart";
import "package:skepr_ui/skepr_ui.dart";

class TextF extends StatefulWidget {
  const TextF({
    super.key,
    required this.controller,
    this.onSubmitted,
    this.onTap,
    this.onSubmite,
    this.withButton,
    required this.disableButton,
    this.focusNode,
    this.maxLength,
    this.maxLines = 1,
    required this.isPass,
    required this.hasBorder,
    required this.wBG,
    this.bg,
    required this.textAlign,
    this.onChanged,
    required this.decoration,
    required this.desabled,
    this.validate,
    this.margin,
    required this.type,
    this.keyType,
    this.autofillHints,
    this.actionButtons,
    this.contentInsertionConfiguration,
  });

  final TextEditingController controller;
  final Function(String)? onSubmitted;
  final Function()? onTap, onSubmite;
  final IconData? withButton;
  final bool disableButton;
  final FocusNode? focusNode;
  final int? maxLength;
  final int? maxLines;
  final bool isPass, hasBorder, desabled;
  final bool wBG;
  final Color? bg;
  final TextAlign textAlign;
  final Function(String)? onChanged;
  final InputDecoration decoration;
  final String? Function(String?)? validate;
  final EdgeInsets? margin;
  final InputType type;
  final TextInputType? keyType;
  final Iterable<String>? autofillHints;
  final List<Widget>? actionButtons;
  final ContentInsertionConfiguration? contentInsertionConfiguration;

  @override
  State<TextF> createState() => _TextFState();
}

class _TextFState extends State<TextF> {
  late bool _obscureText;

  @override
  void initState() {
    super.initState();
    _obscureText = widget.isPass;
  }

  @override
  Widget build(BuildContext context) {
    final multiLines = widget.type == InputType.textArea;

    return FormField(
      validator: widget.validate,
      initialValue: widget.controller.text,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      builder: (state) {
        final effectiveBg =
            widget.bg ??
            (state.hasError
                ? context.error.withValues(alpha: 0.1)
                : Colors.transparent);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MyMaterial(
              whiteBG: widget.wBG,
              hasShadow: false,
              hasBorder: widget.hasBorder,
              margin:
                  widget.margin ??
                  const EdgeInsets.symmetric(vertical: kSmallPadding),
              child: Container(
                decoration: BoxDecoration(
                  color: effectiveBg,
                  borderRadius: BorderRadius.circular(kSmallBorderRadius),
                ),
                child: Row(
                  crossAxisAlignment: multiLines
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.center,
                  children: [
                    if (widget.withButton != null)
                      Padding(
                        padding: const EdgeInsets.all(kSmallPadding / 2),
                        child: _buildButton(context),
                      ),
                    Expanded(
                      child: TextField(
                        controller: widget.controller,
                        obscureText: _obscureText,
                        maxLength: widget.maxLength,
                        maxLines: _obscureText ? 1 : widget.maxLines,
                        textAlign: widget.textAlign,
                        enabled: !widget.desabled,
                        onTap: widget.onTap,
                        focusNode: widget.focusNode,
                        autofillHints: widget.autofillHints,
                        keyboardType: multiLines
                            ? TextInputType.multiline
                            : widget.keyType,
                        onSubmitted: (value) {
                          widget.onSubmite?.call();
                          widget.onSubmitted?.call(widget.controller.text);
                        },
                        onChanged: (value) {
                          state.didChange(value);
                          widget.onChanged?.call(value);
                        },
                        contentInsertionConfiguration:
                            widget.contentInsertionConfiguration,
                        decoration: widget.decoration.copyWith(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: kSmallPadding,
                            vertical: kMediumPadding,
                          ),
                          filled: false,
                          fillColor: Colors.transparent,
                          errorText: null,
                          errorStyle: const TextStyle(height: 0, fontSize: 0),
                          suffixIconConstraints: widget.isPass
                              ? const BoxConstraints()
                              : null,
                          suffixIcon: widget.isPass
                              ? IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    _obscureText
                                        ? LucideIcons.eye
                                        : LucideIcons.eyeOff,
                                    color: context.secondary,
                                    size: kMediumFont,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureText = !_obscureText;
                                    });
                                  },
                                )
                              : widget.decoration.suffixIcon,
                        ),
                      ),
                    ),
                    if (widget.actionButtons?.isNotEmpty ?? false)
                      Padding(
                        padding: const EdgeInsets.all(kSmallPadding / 2),
                        child: Theme(
                          data: Theme.of(context).copyWith(
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: widget.actionButtons!,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (state.hasError)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: kSmallPadding),
                child: Text(
                  state.errorText ?? "",
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: kSoSmallFont,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildButton(BuildContext context) {
    return InputIconButton(
      icon: widget.withButton!,
      backgroundColor: widget.disableButton
          ? Colors.transparent
          : context.primary,
      iconColor: widget.disableButton ? context.secondary : Colors.white,
      iconSize: kMediumFont + 2,
      onTap: widget.disableButton
          ? null
          : () {
              widget.onSubmite?.call();
              widget.onSubmitted?.call(widget.controller.text);
            },
    );
  }
}

class InputIconButton extends StatelessWidget {
  const InputIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.backgroundColor = Colors.transparent,
    this.iconColor,
    this.iconSize = kMediumFont,
    this.size =
        kMediumFont * 2, // لو صغير على الموبايل خليه 38 أو kMediumFont * 2.3
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color backgroundColor;
  final Color? iconColor;
  final double iconSize;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Icon(
            icon,
            color: iconColor ?? context.secondary,
            size: iconSize,
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
