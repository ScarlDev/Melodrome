import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/controller/player_controller.dart';
import '../theme/melodrome_theme.dart';

/// Barra de progreso interactiva suscrita únicamente al stream de posición (~4 Hz).
class InteractiveSeekBar extends ConsumerStatefulWidget {
  const InteractiveSeekBar({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  ConsumerState<InteractiveSeekBar> createState() => _InteractiveSeekBarState();
}

class _InteractiveSeekBarState extends ConsumerState<InteractiveSeekBar> {
  double? _dragSeconds;

  @override
  Widget build(BuildContext context) {
    final duration = ref.watch(
      playerControllerProvider.select((s) => s.duration),
    );
    final hasQueue = ref.watch(
      playerControllerProvider.select((s) => s.hasQueue),
    );
    final livePosition =
        ref.watch(playbackPositionStreamProvider).asData?.value ??
        Duration.zero;

    final maxSeconds = duration.inMilliseconds / 1000.0;
    final effectiveMax = maxSeconds > 0 ? maxSeconds : 1.0;
    final currentSeconds =
        (_dragSeconds ?? (livePosition.inMilliseconds / 1000.0)).clamp(
          0.0,
          effectiveMax,
        );

    final displayedPosition = Duration(
      milliseconds: (currentSeconds * 1000).round(),
    );

    final slider = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: widget.compact ? 3.0 : 4.0,
        thumbShape: RoundSliderThumbShape(
          enabledThumbRadius: widget.compact ? 5.0 : 6.0,
        ),
        overlayShape: RoundSliderOverlayShape(
          overlayRadius: widget.compact ? 10.0 : 12.0,
        ),
      ),
      child: Slider(
        value: hasQueue ? currentSeconds : 0.0,
        min: 0.0,
        max: effectiveMax,
        onChanged: hasQueue && maxSeconds > 0
            ? (value) => setState(() => _dragSeconds = value)
            : null,
        onChangeEnd: hasQueue && maxSeconds > 0
            ? (value) {
                setState(() => _dragSeconds = null);
                ref
                    .read(playerControllerProvider.notifier)
                    .seek(Duration(milliseconds: (value * 1000).round()));
              }
            : null,
      ),
    );

    if (widget.compact) {
      return Row(
        children: [
          SizedBox(
            width: 38,
            child: Text(
              MelodromeTheme.formatDuration(displayedPosition),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 11,
                color: MelodromeColors.textSecondary,
              ),
            ),
          ),
          Expanded(child: slider),
          SizedBox(
            width: 38,
            child: Text(
              MelodromeTheme.formatDuration(duration),
              style: const TextStyle(
                fontSize: 11,
                color: MelodromeColors.textSecondary,
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        slider,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                MelodromeTheme.formatDuration(displayedPosition),
                style: const TextStyle(
                  fontSize: 12,
                  color: MelodromeColors.textSecondary,
                ),
              ),
              Text(
                MelodromeTheme.formatDuration(duration),
                style: const TextStyle(
                  fontSize: 12,
                  color: MelodromeColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Línea fina de progreso para la base del mini-reproductor móvil.
class MiniProgressLine extends ConsumerWidget {
  const MiniProgressLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final duration = ref.watch(
      playerControllerProvider.select((s) => s.duration),
    );
    final pos =
        ref.watch(playbackPositionStreamProvider).asData?.value ??
        Duration.zero;

    final progress = duration.inMilliseconds > 0
        ? (pos.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return LinearProgressIndicator(
      value: progress,
      minHeight: 2.4,
      backgroundColor: Colors.white12,
      valueColor: const AlwaysStoppedAnimation<Color>(MelodromeColors.accent),
    );
  }
}
