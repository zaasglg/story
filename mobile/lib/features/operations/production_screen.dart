import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';
import 'work_screen.dart';

class ProductionScreen extends StatelessWidget {
  const ProductionScreen({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: AppText(
          'Часы и объём за каждый рабочий день вносит администратор.',
        ),
      ),
      Expanded(child: WorkScreen(path: '/workers/me/work-days')),
    ],
  );
}
