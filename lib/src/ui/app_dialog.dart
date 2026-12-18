part of 'screens.dart';

class _AppDialog extends StatelessWidget {
  const _AppDialog({
    required this.title,
    required this.content,
    this.actions = const [],
    this.showClose = false,
    this.onClose,
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;
  final bool showClose;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const insets = EdgeInsets.symmetric(
      horizontal: AppLayout.gutter,
      vertical: AppLayout.smallGap,
    );
    const buttonSize = WidgetStatePropertyAll(Size(0, AppLayout.controlHeight));
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight =
            constraints.maxHeight -
            MediaQuery.viewInsetsOf(context).vertical -
            insets.vertical;
        // Keep the title and footer visible unless the keyboard leaves too little room.
        final textScale =
            MediaQuery.textScalerOf(context).scale(AppTypeScale.body) /
            AppTypeScale.body;
        final shortViewport = availableHeight < 240 * textScale;
        final scrollActions = shortViewport && actions.isNotEmpty;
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
            constraints: const BoxConstraints(minWidth: 280, maxWidth: 480),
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
                        children: actions,
                      ),
                    ],
                  )
                : content,
            actions: scrollActions || actions.isEmpty ? null : actions,
            actionsPadding: const EdgeInsets.fromLTRB(
              AppLayout.gutter,
              0,
              AppLayout.gutter,
              AppLayout.gutter,
            ),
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
