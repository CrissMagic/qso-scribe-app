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
  final AppActionPair? actionPair;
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

ButtonStyle _dangerDialogAction(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: colors.error,
    foregroundColor: colors.onError,
    minimumSize: const Size(0, AppLayout.primaryActionHeight),
  );
}
