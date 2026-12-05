import 'package:material_ui/material_ui.dart';

import '../utils/currency_utils.dart';

/// Displays an INR-formatted monetary amount that animates smoothly on value
/// changes while snapping instantly when OS Reduce Motion is enabled.
class AnimatedInrText extends StatelessWidget {
  const AnimatedInrText({
    super.key,
    required this.amount,
    this.style,
    this.duration = const Duration(milliseconds: 320),
  });

  final double amount;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final effectiveDuration =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: amount),
      duration: effectiveDuration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedAmount, _) {
        return Text(
          InrFormatter.format(animatedAmount),
          style: style,
        );
      },
    );
  }
}
