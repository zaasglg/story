import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';

/// Material dropdown with the same validation contract as other form fields.
class MaterialSelectField<T> extends DropdownButtonFormField<T> {
  MaterialSelectField({
    super.key,
    super.initialValue,
    super.validator,
    required List<DropdownMenuItem<T>> super.items,
    required super.onChanged,
    InputDecoration decoration = const InputDecoration(),
    super.isExpanded = true,
  }) : super(
         decoration: decoration.copyWith(
           filled: true,
           fillColor: AppColors.surfaceContainerLow,
           contentPadding: const EdgeInsets.symmetric(
             horizontal: AppSpacing.md,
             vertical: AppSpacing.sm,
           ),
           enabledBorder: OutlineInputBorder(
             borderRadius: BorderRadius.circular(AppRadius.sm),
             borderSide: BorderSide(color: AppColors.outlineVariant),
           ),
           focusedBorder: OutlineInputBorder(
             borderRadius: BorderRadius.circular(AppRadius.sm),
             borderSide: BorderSide(color: AppColors.primary, width: 1.5),
           ),
         ),
         style: TextStyle(
           fontFamily: 'Manrope',
           fontFamilyFallback: const ['RobotoFlex'],
           fontSize: 14,
           fontWeight: FontWeight.w500,
           color: AppColors.onSurface,
         ),
         icon: Container(
           padding: const EdgeInsets.all(AppSpacing.sm),
           decoration: BoxDecoration(
             color: AppColors.surface,
             borderRadius: BorderRadius.circular(AppRadius.sm),
           ),
           child: Icon(
             LucideIcons.chevronDown,
             size: 16,
             color: AppColors.onSurfaceVariant,
           ),
         ),
         borderRadius: BorderRadius.circular(AppRadius.lg),
         elevation: 4,
         dropdownColor: AppColors.surfaceContainerLow,
         itemHeight: null,
         menuMaxHeight: 360,
         padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
       );
}
