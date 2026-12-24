import "package:flutter/material.dart";
import "package:skepr_ui/skepr_ui.dart";

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.bigTitle = false,
    this.centerTitle = false,
    this.markdown = false,
    this.actionButtons = const [],
    this.isLoading = false,
    this.listItems = const [],
  });

  final dynamic title;
  final bool bigTitle, centerTitle, markdown, isLoading;
  final List<SectionHeaderButton> actionButtons;
  final List listItems;

  bool get isMarkdown => markdown || SkeprMarkdown.latexRegex.hasMatch(title);

  @override
  Widget build(BuildContext context) {
    final actions = actionButtons.isEmpty ? null : _actions(context);
    final header = _title(context);

    return Padding(
      padding: const EdgeInsets.only(
        right: kMediumPadding,
        left: kSmallPadding,
        bottom: kSmallPadding,
      ),
      child: bigTitle
          ? Stack(
              alignment: Alignment.bottomCenter,
              children: [
                if (title != null)
                  Container(
                    width: double.infinity,
                    alignment: SkeprMaterial.isRTL
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: header,
                  ),
                if (actions != null)
                  PositionedDirectional(end: 0, bottom: 0, child: actions),
              ],
            )
          : LayoutBuilder(
              builder: (context, c) {
                final dir = SkeprMaterial.isRTL
                    ? TextDirection.rtl
                    : TextDirection.ltr;
                final scaler = MediaQuery.textScalerOf(context);

                if (title is! String) return _row(header, actions);

                final tp = TextPainter(
                  text: TextSpan(
                    text: _label,
                    style: DefaultTextStyle.of(
                      context,
                    ).style.copyWith(fontSize: kSoSmallFont),
                  ),
                  maxLines: 1,
                  textDirection: dir,
                  textScaler: scaler,
                )..layout();

                var aw = 0.0;
                for (final b in actionButtons) {
                  aw += 20 + kSmallPadding * 2;
                  if (!b.hideTitle && (b.title?.isNotEmpty ?? false)) {
                    final p = TextPainter(
                      text: TextSpan(
                        text: b.title,
                        style: DefaultTextStyle.of(context).style,
                      ),
                      maxLines: 1,
                      textDirection: dir,
                      textScaler: scaler,
                    )..layout();
                    aw += p.width + 6;
                    p.dispose();
                  }
                }
                final fits = tp.width + aw + kSmallPadding <= c.maxWidth;
                tp.dispose();

                return fits
                    ? _row(header, actions)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (title != null) header,
                          if (actions != null) ...[
                            const SizedBox(height: kSmallPadding),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: actions,
                            ),
                          ],
                        ],
                      );
              },
            ),
    );
  }

  String get _label =>
      "$title${listItems.isNotEmpty ? " (${listItems.length})" : ""}";

  Widget _title(BuildContext context) {
    if (title == null) return const SizedBox.shrink();
    final fs = bigTitle ? kLargeFont : kSoSmallFont;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: bigTitle ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Flexible(
          fit: bigTitle ? FlexFit.tight : FlexFit.loose,
          child: title is String
              ? (isMarkdown
                    ? SkeprMarkdown(
                        title as String,
                        centerContent: centerTitle,
                        fontSize: fs,
                        padding: EdgeInsets.zero,
                      )
                    : SelectableText(
                        title as String,
                        textAlign: (bigTitle && centerTitle)
                            ? TextAlign.center
                            : null,
                        style: TextStyle(fontSize: fs),
                      ))
              : title as Widget,
        ),
        if (listItems.isNotEmpty)
          Text(
            " (${listItems.length})",
            style: TextStyle(fontSize: kSoSmallFont, color: context.secondary),
          ),
      ],
    );
  }

  Widget _row(Widget header, Widget? actions) => Row(
    children: [
      Expanded(
        child: Align(
          alignment: SkeprMaterial.isRTL
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: header,
        ),
      ),
      if (actions != null) ...[const SizedBox(width: kSmallPadding), actions],
    ],
  );

  Widget _actions(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final b in actionButtons)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSmallPadding),
          child: Directionality(
            textDirection: SkeprMaterial.isRTL
                ? TextDirection.ltr
                : TextDirection.rtl,
            child: TextIcon(
              b.title ?? "",
              icon: b.icon,
              hideText: b.hideTitle,
              color: context.text.withValues(alpha: 0.5),
              onPressed: isLoading ? () {} : b.onTap,
            ),
          ),
        ),
    ],
  );
}

class SectionHeaderButton {
  final void Function() onTap;
  final IconData icon;
  final String? title;
  final bool hideTitle;

  const SectionHeaderButton({
    required this.onTap,
    required this.icon,
    this.title,
    this.hideTitle = true,
  });
}
