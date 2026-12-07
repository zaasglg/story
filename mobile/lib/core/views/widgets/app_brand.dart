import 'package:material_ui/material_ui.dart';

import '../../../app/design_tokens.dart';
import '../../localization/localized_widgets.dart';

/// The architectural ALASH mark and wordmark shared by entry and workspace.
class AppBrand extends StatelessWidget {
  const AppBrand({
    this.compact = false,
    this.showDescriptor = false,
    super.key,
  });
  final bool compact;
  final bool showDescriptor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'Atlas Holding',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AtlasBrandMark(color: theme.colorScheme.primary),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ATLAS HOLDING',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.7,
                    ),
                  ),
                  if (showDescriptor && !compact)
                    AppText(
                      'Рабочее пространство',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AtlasBrandMark extends StatelessWidget {
  const AtlasBrandMark({
    required this.color,
    this.size = AppSizes.brandMark,
    super.key,
  });
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ATLAS HOLDING',
    child: CustomPaint(size: Size.square(size), painter: _AlashMark(color)),
  );
}

class _AlashMark extends CustomPainter {
  const _AlashMark(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    // Three rising beams form an open architectural A without a letter tile.
    final path = Path()
      ..moveTo(size.width * .04, size.height * .88)
      ..lineTo(size.width * .43, size.height * .08)
      ..lineTo(size.width * .60, size.height * .08)
      ..lineTo(size.width * .23, size.height * .88)
      ..close()
      ..moveTo(size.width * .49, size.height * .40)
      ..lineTo(size.width * .63, size.height * .40)
      ..lineTo(size.width * .86, size.height * .88)
      ..lineTo(size.width * .67, size.height * .88)
      ..close()
      ..moveTo(size.width * .39, size.height * .68)
      ..lineTo(size.width * .57, size.height * .68)
      ..lineTo(size.width * .66, size.height * .88)
      ..lineTo(size.width * .30, size.height * .88)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_AlashMark oldDelegate) => oldDelegate.color != color;
}
