part of 'screens.dart';

typedef _MapLabel = ({
  String text,
  Rect anchor,
  Alignment preferred,
  bool grid,
});

enum _MapOverlay { caption, north, legend, retry }

class _MapLabelLayout extends MultiChildLayoutDelegate {
  _MapLabelLayout(this.labels, this.glyphs);

  final List<_MapLabel> labels;
  final List<Rect> glyphs;

  @override
  void performLayout(Size size) {
    final viewport = (Offset.zero & size).deflate(6);
    final occupied = [...glyphs];

    void placeOverlay(_MapOverlay id, EdgeInsets inset, Alignment alignment) {
      if (!hasChild(id)) return;
      final area = inset.deflateRect(Offset.zero & size);
      final child = layoutChild(id, BoxConstraints.loose(area.size));
      final offset =
          area.topLeft +
          alignment.alongOffset(
            Offset(area.width - child.width, area.height - child.height),
          );
      positionChild(id, offset);
      occupied.add(offset & child);
    }

    placeOverlay(
      _MapOverlay.caption,
      const EdgeInsets.only(left: 8, right: 30),
      Alignment.topLeft,
    );
    placeOverlay(
      _MapOverlay.north,
      const EdgeInsets.only(top: 10, right: 10),
      Alignment.topRight,
    );
    placeOverlay(
      _MapOverlay.legend,
      const EdgeInsets.fromLTRB(9, 0, 9, 9),
      Alignment.bottomLeft,
    );
    placeOverlay(
      _MapOverlay.retry,
      const EdgeInsets.only(right: 4, bottom: 2),
      Alignment.bottomRight,
    );

    for (final (index, label) in labels.indexed) {
      final child = layoutChild(
        index,
        BoxConstraints(maxWidth: viewport.width / 2),
      );
      final placement = _placeLabel(label, child, viewport, occupied);
      // A dense view can lack room for a caption. Its marker and station list
      // still expose the log. The map clips the unplaced label.
      positionChild(index, placement?.topLeft ?? Offset(0, size.height));
      if (placement != null) occupied.add(placement);
    }
  }

  Rect? _placeLabel(
    _MapLabel label,
    Size size,
    Rect viewport,
    List<Rect> occupied,
  ) {
    const positions = [
      Alignment.topCenter,
      Alignment.centerRight,
      Alignment.centerLeft,
      Alignment.bottomCenter,
      Alignment.topRight,
      Alignment.topLeft,
      Alignment.bottomRight,
      Alignment.bottomLeft,
    ];
    for (final gap in [4.0, 10.0, 19.0, 30.0, 44.0]) {
      for (final alignment in {label.preferred, ...positions}) {
        final candidate = Rect.fromCenter(
          center:
              label.anchor.center +
              Offset(
                alignment.x * (label.anchor.width / 2 + size.width / 2 + gap),
                alignment.y * (label.anchor.height / 2 + size.height / 2 + gap),
              ),
          width: size.width,
          height: size.height,
        );
        final rect = candidate.shift(
          Offset(
            candidate.left.clamp(viewport.left, viewport.right - size.width) -
                candidate.left,
            candidate.top.clamp(viewport.top, viewport.bottom - size.height) -
                candidate.top,
          ),
        );
        if (!occupied.any(rect.inflate(3).overlaps)) {
          return rect;
        }
      }
    }
    return null;
  }

  @override
  bool shouldRelayout(_MapLabelLayout oldDelegate) =>
      oldDelegate.labels != labels || oldDelegate.glyphs != glyphs;
}

class _MapLabelText extends StatelessWidget {
  const _MapLabelText(this.label);

  final _MapLabel label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = theme.textTheme.appMicroLabel.copyWith(
      color: label.grid ? colors.primary : colors.onSurface,
      shadows: label.grid
          ? null
          : [Shadow(color: colors.surface, blurRadius: 3)],
    );
    final text = Text(
      label.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: label.grid
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: .94),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 1,
                  ),
                  child: text,
                ),
              )
            : text,
      ),
    );
  }
}
