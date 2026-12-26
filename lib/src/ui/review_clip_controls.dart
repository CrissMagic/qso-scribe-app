part of 'screens.dart';

class _ReviewClipPlayback extends ChangeNotifier {
  _ReviewClipPlayback(this._service) {
    _lifecycle = AppLifecycleListener(onInactive: () => unawaited(stop()));
  }

  final LocalAudioPlaybackService _service;
  late final AppLifecycleListener _lifecycle;
  Object? _request;
  (String, ReviewAudioWindow, bool)? active;
  (String, ReviewAudioWindow)? failed;
  bool preparing = false;

  Future<void> toggle(
    String path,
    ReviewAudioWindow window,
    bool reduce,
  ) async {
    if (active == (path, window, reduce)) {
      await stop();
      return;
    }
    final request = _request = Object();
    active = (path, window, reduce);
    failed = null;
    preparing = true;
    notifyListeners();
    try {
      await _service.playReviewClip(
        path,
        window,
        reduceNoise: reduce,
        onReady: () {
          if (_request != request) return;
          preparing = false;
          notifyListeners();
        },
      );
    } catch (_) {
      if (_request == request) failed = (path, window);
    } finally {
      if (_request == request) {
        _request = null;
        active = null;
        preparing = false;
        notifyListeners();
      }
    }
  }

  Future<void> stop() async {
    if (_request == null) return;
    _request = null;
    active = null;
    preparing = false;
    notifyListeners();
    await _service.stop().catchError((Object _) {});
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_request != null) {
      _request = null;
      unawaited(_service.stop().catchError((Object _) {}));
    }
    super.dispose();
  }
}

class _ReviewClipControls extends StatelessWidget {
  const _ReviewClipControls({
    required this.playback,
    required this.path,
    required this.window,
    this.enabled = true,
    this.showTime = true,
  });

  final _ReviewClipPlayback playback;
  final String path;
  final ReviewAudioWindow window;
  final bool enabled;
  final bool showTime;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) {
        final original = playback.active == (path, window, false);
        final reduced = playback.active == (path, window, true);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showTime)
              Text(
                _formatSpeechWindow(window.$1, window.$2),
                style: Theme.of(context).textTheme.appSupporting,
              ),
            Wrap(
              spacing: AppLayout.smallGap,
              children: [
                TextButton.icon(
                  onPressed: enabled
                      ? () => playback.toggle(path, window, false)
                      : null,
                  icon: Icon(original ? Icons.stop : Icons.play_arrow),
                  label: Text(
                    original
                        ? l10n.reviewStopOriginal
                        : l10n.reviewPlayOriginal,
                  ),
                ),
                if (supportsReviewAudioClip(path))
                  TextButton.icon(
                    onPressed: enabled
                        ? () => playback.toggle(path, window, true)
                        : null,
                    icon: Icon(reduced ? Icons.stop : Icons.graphic_eq),
                    label: Text(
                      reduced ? l10n.reviewStopReduced : l10n.reviewPlayReduced,
                    ),
                  ),
              ],
            ),
            if (playback.preparing && (original || reduced))
              Semantics(
                liveRegion: true,
                child: Text(l10n.reviewPreparingClip),
              ),
            if (playback.failed == (path, window))
              Semantics(
                liveRegion: true,
                child: Text(l10n.audioPlaybackFailed),
              ),
          ],
        );
      },
    );
  }
}
