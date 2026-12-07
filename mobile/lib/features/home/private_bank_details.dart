import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/localized_widgets.dart';
import '../../core/widgets/record_details_sheet.dart';

String maskedBankIban(String iban) => iban.length < 6
    ? '••••'
    : '${iban.substring(0, 2)} •••• ${iban.substring(iban.length - 4)}';

class PrivateBankDetails extends StatefulWidget {
  const PrivateBankDetails({required this.account, super.key});
  final Map<String, dynamic> account;

  @override
  State<PrivateBankDetails> createState() => _PrivateBankDetailsState();
}

class _PrivateBankDetailsState extends State<PrivateBankDetails> {
  bool _visible = false;
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final iban = '${widget.account['iban'] ?? ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppText('Доступно только вам'),
        const SizedBox(height: 12),
        RecordDetailField(
          label: 'Банк',
          value: '${widget.account['bank_name'] ?? ''}',
        ),
        RecordDetailField(
          label: 'IBAN',
          value: _visible ? iban : maskedBankIban(iban),
        ),
        RecordDetailField(
          label: 'Владелец',
          value: '${widget.account['account_holder'] ?? ''}',
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => setState(() => _visible = !_visible),
              icon: Icon(_visible ? LucideIcons.eyeOff : LucideIcons.eye),
              label: AppText(_visible ? 'Скрыть' : 'Показать'),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: iban));
                if (mounted) setState(() => _copied = true);
              },
              icon: Icon(_copied ? LucideIcons.check : LucideIcons.copy),
              label: AppText(_copied ? 'IBAN скопирован' : 'Копировать'),
            ),
          ],
        ),
      ],
    );
  }
}
