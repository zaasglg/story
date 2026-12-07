import 'voice_player.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/localization/translations.dart';

/// The server derives authorship from the authenticated account.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({required this.message, super.key});

  final Map<String, dynamic> message;

  @override
  Widget build(BuildContext context) {
    final own = message['is_own'] == true;
    final name = (message['sender_name'] as String?)?.trim();
    final author = own
        ? tr(context, 'Вы')
        : (name == null || name.isEmpty ? tr(context, 'Пользователь') : name);
    final date = DateTime.tryParse(message['created_at'] as String? ?? '')
        ?.toLocal();
    final time = date == null
        ? ''
        : '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    final initials = author
        .split(RegExp(r'\s+'))
        .take(2)
        .map((part) => part.characters.first)
        .join()
        .toUpperCase();
    final authorColor = AppColors.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        mainAxisAlignment: own
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!own) ...[
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.surfaceContainerHigh,
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: authorColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .78,
              ),
              child: Container(
                key: ValueKey(own ? 'outgoing-bubble' : 'incoming-bubble'),
                padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
                decoration: BoxDecoration(
                  color: own
                      ? AppColors.primaryContainer
                      : AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(17),
                    topRight: const Radius.circular(17),
                    bottomLeft: Radius.circular(own ? 17 : 5),
                    bottomRight: Radius.circular(own ? 5 : 17),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.shadow.withValues(alpha: .05),
                      offset: Offset(0, 1),
                      blurRadius: 1,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: own ? AppColors.onPrimaryContainer : authorColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (message['voice_url'] != null)
                      VoicePlayer(
                        url: '${message['voice_url']}',
                        durationMs: (message['voice_duration_ms'] as num)
                            .toInt(),
                        mime: '${message['voice_mime']}',
                      )
                    else
                      Text(
                        message['body'] as String,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.3,
                          color: own
                              ? AppColors.onPrimaryContainer
                              : AppColors.onSurface,
                        ),
                      ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          time,
                          style: TextStyle(
                            fontSize: 11,
                            color: own
                                ? AppColors.onPrimaryContainer
                                : AppColors.onSurfaceVariant,
                          ),
                        ),
                        if (own) ...[
                          const SizedBox(width: 4),
                          Icon(
                            LucideIcons.check,
                            size: 12,
                            color: AppColors.onPrimaryContainer,
                            semanticLabel: tr(context, 'Отправлено'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (own) const SizedBox(width: 2),
        ],
      ),
    );
  }
}
