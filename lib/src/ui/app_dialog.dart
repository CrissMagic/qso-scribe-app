part of 'screens.dart';

class _AppDialog extends StatelessWidget {
  const _AppDialog({
    required this.title,
    required this.content,
    this.actions = const [],
    this.actionPair,
    this.showClose = false,
    this.onClose,
  }) : assert(actionPair == null || actions.length == 0);

  final Widget title;
  final Widget content;
  final List<Widget> actions;
  final _DialogActionPair? actionPair;
  final bool showClose;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const insets = EdgeInsets.symmetric(
      horizontal: AppLayout.gutter,
      vertical: AppLayout.smallGap,
    );
    const dialogConstraints = BoxConstraints(minWidth: 280, maxWidth: 480);
    const actionsPadding = EdgeInsets.fromLTRB(
      AppLayout.gutter,
      0,
      AppLayout.gutter,
      AppLayout.gutter,
    );
    const buttonSize = WidgetStatePropertyAll(Size(0, AppLayout.controlHeight));
    return LayoutBuilder(
      builder: (context, constraints) {
        final keyboard = MediaQuery.viewInsetsOf(context);
        final availableHeight =
            constraints.maxHeight - keyboard.vertical - insets.vertical;
        final actionWidth =
            (constraints.maxWidth - keyboard.horizontal - insets.horizontal)
                .clamp(0.0, dialogConstraints.maxWidth) -
            actionsPadding.horizontal;
        final footer = actionPair?.build(context, actionWidth) ?? actions;
        // Keep the title and footer visible unless the keyboard leaves too little room.
        final textScale =
            MediaQuery.textScalerOf(context).scale(AppTypeScale.body) /
            AppTypeScale.body;
        final shortViewport = availableHeight < 240 * textScale;
        final scrollActions = shortViewport && footer.isNotEmpty;
        return Theme(
          data: theme.copyWith(
            filledButtonTheme: FilledButtonThemeData(
              style: (theme.filledButtonTheme.style ?? const ButtonStyle())
                  .copyWith(minimumSize: buttonSize),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: (theme.outlinedButtonTheme.style ?? const ButtonStyle())
                  .copyWith(minimumSize: buttonSize),
            ),
            textButtonTheme: TextButtonThemeData(
              style: (theme.textButtonTheme.style ?? const ButtonStyle())
                  .copyWith(minimumSize: buttonSize),
            ),
          ),
          child: AlertDialog(
            scrollable: shortViewport,
            constraints: dialogConstraints,
            insetPadding: insets,
            titlePadding: EdgeInsets.fromLTRB(
              AppLayout.gutter,
              showClose ? AppLayout.smallGap : AppLayout.gutter,
              AppLayout.gutter,
              AppLayout.groupGap,
            ),
            title: showClose
                ? Row(
                    children: [
                      Expanded(child: title),
                      IconButton(
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(
                            AppLayout.controlHeight,
                          ),
                        ),
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).closeButtonLabel,
                        onPressed: onClose,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  )
                : title,
            contentPadding: const EdgeInsets.fromLTRB(
              AppLayout.gutter,
              0,
              AppLayout.gutter,
              AppLayout.gutter,
            ),
            content: !shortViewport
                ? SingleChildScrollView(child: content)
                : scrollActions
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppLayout.groupGap,
                    children: [
                      content,
                      OverflowBar(
                        alignment: MainAxisAlignment.end,
                        overflowAlignment: OverflowBarAlignment.end,
                        spacing: AppLayout.smallGap,
                        overflowSpacing: AppLayout.smallGap,
                        children: footer,
                      ),
                    ],
                  )
                : content,
            actions: scrollActions || footer.isEmpty ? null : footer,
            actionsPadding: actionsPadding,
            buttonPadding: const EdgeInsets.symmetric(
              horizontal: AppLayout.smallGap,
            ),
            actionsOverflowButtonSpacing: AppLayout.smallGap,
          ),
        );
      },
    );
  }
}

class _DialogActionPair {
  const _DialogActionPair({
    required this.secondaryLabel,
    required this.onSecondary,
    required this.primaryLabel,
    required this.onPrimary,
    this.outlineSecondary = true,
  });

  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool outlineSecondary;

  List<Widget> build(BuildContext context, double availableWidth) {
    const padding = EdgeInsets.symmetric(horizontal: AppLayout.gutter);
    const style = ButtonStyle(padding: WidgetStatePropertyAll(padding));
    final textStyle = Theme.of(context).textTheme.appControlLabel;
    double buttonWidth(String label) {
      final labelWidth = TextPainter.computeWidth(
        text: TextSpan(text: label, style: textStyle),
        textDirection: Directionality.of(context),
        locale: Localizations.localeOf(context),
        textScaler: MediaQuery.textScalerOf(context),
      );
      return (labelWidth + padding.horizontal)
          .clamp(AppLayout.controlHeight, double.infinity)
          .ceilToDouble();
    }

    final secondary = Text(secondaryLabel, textAlign: TextAlign.center);
    final buttons = [
      if (outlineSecondary)
        OutlinedButton(onPressed: onSecondary, style: style, child: secondary)
      else
        TextButton(onPressed: onSecondary, style: style, child: secondary),
      FilledButton(
        onPressed: onPrimary,
        style: style,
        child: Text(primaryLabel, textAlign: TextAlign.center),
      ),
    ];
    final rowWidth =
        buttonWidth(secondaryLabel) +
        AppLayout.smallGap +
        buttonWidth(primaryLabel);
    if (rowWidth <= availableWidth) return buttons;
    return [
      SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppLayout.smallGap,
          children: buttons,
        ),
      ),
    ];
  }
}

ButtonStyle _dangerDialogAction(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: colors.error,
    foregroundColor: colors.onError,
    minimumSize: const Size(0, AppLayout.primaryActionHeight),
  );
}
