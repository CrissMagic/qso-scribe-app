import 'package:flutter/material.dart';

import 'theme.dart';

class AppActionPair {
  const AppActionPair({
    required this.secondaryLabel,
    required this.onSecondary,
    required this.primaryLabel,
    required this.onPrimary,
    this.outlineSecondary = true,
    this.primaryHeight = AppLayout.controlHeight,
  });

  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool outlineSecondary;
  final double primaryHeight;

  List<Widget> build(BuildContext context, double availableWidth) {
    const padding = EdgeInsets.symmetric(horizontal: AppLayout.gutter);
    const style = ButtonStyle(
      padding: WidgetStatePropertyAll(padding),
      minimumSize: WidgetStatePropertyAll(Size(0, AppLayout.controlHeight)),
    );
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
        style: style.copyWith(
          minimumSize: WidgetStatePropertyAll(Size(0, primaryHeight)),
        ),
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
