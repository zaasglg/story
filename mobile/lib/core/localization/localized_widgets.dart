import 'package:material_ui/material_ui.dart';

import 'translations.dart';

/// Keeps user content intact; only complete catalog messages are translated.
class AppText extends StatelessWidget {
  const AppText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis = TextWidthBasis.parent,
    this.textHeightBehavior,
    this.selectionColor,
  });
  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) => Text(
    tr(context, data),
    style: style,
    strutStyle: strutStyle,
    textAlign: textAlign,
    textDirection: textDirection,
    locale: locale,
    softWrap: softWrap,
    overflow: overflow,
    textScaler: textScaler,
    maxLines: maxLines,
    semanticsLabel: semanticsLabel == null
        ? null
        : tr(context, semanticsLabel!),
    textWidthBasis: textWidthBasis,
    textHeightBehavior: textHeightBehavior,
    selectionColor: selectionColor,
  );
}

extension TranslatedInputDecoration on InputDecoration {
  InputDecoration localized(BuildContext context) => copyWith(
    labelText: labelText == null ? null : tr(context, labelText!),
    hintText: hintText == null ? null : tr(context, hintText!),
    helperText: helperText == null ? null : tr(context, helperText!),
    errorText: errorText == null ? null : tr(context, errorText!),
    counterText: counterText == null ? null : tr(context, counterText!),
    semanticCounterText: semanticCounterText == null
        ? null
        : tr(context, semanticCounterText!),
  );
}

String? Function(String?) localizedValidator(
  BuildContext context,
  String? Function(String?) validator,
) => (value) {
  final error = validator(value);
  return error == null ? null : tr(context, error);
};
