import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../app/design_tokens.dart';
import '../../core/localization/localized_widgets.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/auth_repository.dart';
import 'worker_pass_card.dart';

import '../../core/storage/account_scope.dart';

final accessDataProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, path) async {
      ref.watch(accountScopeProvider);
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>(path);
      return response.data!;
    });

class PassRatingScreen extends ConsumerStatefulWidget {
  const PassRatingScreen({required this.isPass, super.key});
  final bool isPass;

  @override
  ConsumerState<PassRatingScreen> createState() => _PassRatingScreenState();
}

class _PassRatingScreenState extends ConsumerState<PassRatingScreen> {
  Timer? timer;
  int ticks = 0;
  bool? lastQrValid;

  @override
  void initState() {
    super.initState();
    if (widget.isPass) {
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !TickerMode.valuesOf(context).enabled) return;
        if (WidgetsBinding.instance.lifecycleState != null &&
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          return;
        }
        final data = ref
            .read(accessDataProvider('/workers/me/pass'))
            .asData
            ?.value;
        final valid = data != null && passQrIsValid(data);
        if (lastQrValid != valid) setState(() => lastQrValid = valid);
        if (++ticks % 60 == 0) {
          ref.invalidate(accessDataProvider('/workers/me/pass'));
        }
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = accessDataProvider(
      widget.isPass ? '/workers/me/pass' : '/workers/me/rating',
    );
    return ref
        .watch(provider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: FilledButton(
              onPressed: () => ref.invalidate(provider),
              child: const AppText('Қайта жүктеу'),
            ),
          ),
          data: (data) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(provider);
              await ref.read(provider.future);
            },
            child: widget.isPass
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      WorkerPassCard(
                        data: data,
                        onEnlarge: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const _LargePassQrScreen(),
                          ),
                        ),
                        onRefresh: () => ref.invalidate(provider),
                        onCopy: () async {
                          if (!passQrIsValid(data)) return;
                          var copied = false;
                          try {
                            await Clipboard.setData(
                              ClipboardData(text: data['qr_payload'] as String),
                            );
                            copied = true;
                          } catch (_) {
                            /* Clipboard can be unavailable in a browser. */
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: AppText(
                                  copied ? 'Код көшірілді' : 'Кодты көшіру мүмкін болмады. QR көрсетіңіз.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  )
                : RatingDetailsView(data: data),
          ),
        );
  }
}

class RatingDetailsView extends StatelessWidget {
  const RatingDetailsView({required this.data, super.key});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final rating = double.tryParse('${data['rating']}') ?? 5;
    final history = (data['history'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .reversed
        .toList();
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          sliver: SliverList.list(
            children: [
              RatingHero(rating: rating),
              const SizedBox(height: AppSpacing.md),
              const RatingRulesCard(),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Почему рейтинг изменился',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.xs),
              AppText(
                'Здесь показаны все начисления и снижения.',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),
              if (history.isEmpty) const RatingHistoryEmpty(),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSizes.navigationHeight + AppSpacing.xl,
          ),
          sliver: SliverList.builder(
            itemCount: history.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: RatingHistoryCard(event: history[index]),
            ),
          ),
        ),
      ],
    );
  }
}

class RatingHero extends StatelessWidget {
  const RatingHero({required this.rating, super.key});

  final double rating;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final positive = rating >= 4.5;
    final color = positive ? AppColors.success : theme.colorScheme.error;
    final status = rating >= 4.9
        ? 'Отличный рейтинг'
        : rating >= 4
        ? 'Хороший рейтинг'
        : rating >= 3
        ? 'Рейтинг снижен'
        : 'Низкий рейтинг';
    final explanation = rating >= 5
        ? 'Сейчас нет активных снижений.'
        : 'Текущая оценка учитывает все неотменённые события.';
    return Semantics(
      label: 'Текущий рейтинг ${rating.toStringAsFixed(1)} из 5. $status',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        'Ваш рейтинг',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        rating.toStringAsFixed(1),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: AppSizes.buttonHeight,
                  height: AppSizes.buttonHeight,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(LucideIcons.star, color: color),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: LinearProgressIndicator(
                value: (rating / 5).clamp(0, 1),
                minHeight: AppSpacing.sm,
                color: color,
                backgroundColor: color.withValues(alpha: .12),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppText(
              status,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            AppText(
              explanation,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RatingRulesCard extends StatelessWidget {
  const RatingRulesCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer
          .withValues(alpha: .5),
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.info, size: AppSpacing.lg),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppText(
                'Как считается рейтинг',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        SizedBox(height: AppSpacing.sm),
        AppText('• Начальная оценка — 5,0.'),
        SizedBox(height: AppSpacing.xs),
        AppText('• Подтверждённое отсутствие: −0,1.'),
        SizedBox(height: AppSpacing.xs),
        AppText('• 14 дней без прогулов: +0,1.'),
        SizedBox(height: AppSpacing.xs),
        AppText('• Ошибочное событие может быть отменено.'),
      ],
    ),
  );
}

class RatingHistoryEmpty extends StatelessWidget {
  const RatingHistoryEmpty({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: const Column(
      children: [
        Icon(LucideIcons.circleCheckBig, size: AppSpacing.xl),
        SizedBox(height: AppSpacing.sm),
        AppText(
          'Изменений ещё нет',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: AppSpacing.xs),
        AppText(
          'Рейтинг остаётся на начальном уровне 5,0.',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

class RatingHistoryCard extends StatelessWidget {
  const RatingHistoryCard({required this.event, super.key});

  final Map<String, dynamic> event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reversed = event['reversed'] == true;
    final delta = double.tryParse('${event['delta']}') ?? 0;
    final positive = delta >= 0;
    final color = reversed
        ? AppColors.onSurfaceVariant
        : positive
        ? AppColors.success
        : theme.colorScheme.error;
    final before = event['rating_before'];
    final after = event['rating_after'];
    return Opacity(
      opacity: reversed ? .65 : 1,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AppSizes.touchTarget,
              height: AppSizes.touchTarget,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                reversed
                    ? LucideIcons.undo2
                    : positive
                    ? LucideIcons.trendingUp
                    : LucideIcons.trendingDown,
                color: color,
                size: AppSpacing.lg,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppText(
                          ratingEventReason(event),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        reversed
                            ? 'Отменено'
                            : '${positive ? '+' : '−'}${delta.abs().toStringAsFixed(1)}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    ratingEventDate(context, event['event_date']),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  if (before != null && after != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    AppText(
                      'Рейтинг: $before → $after',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  AppText(
                    ratingEventSource(event),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.onSurfaceVariant,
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

String ratingEventReason(Map<String, dynamic> event) =>
    switch ('${event['event_type']}') {
      'ABSENCE' => 'Подтверждённое отсутствие',
      'STREAK_14' => '14 дней без прогулов',
      'ATTENDANCE_REVERSED' => 'Исправление учёта посещаемости',
      _ => '${event['reason'] ?? 'Изменение рейтинга'}',
    };

String ratingEventSource(Map<String, dynamic> event) {
  final source = event['source'] == 'AUTOMATIC'
      ? 'Рассчитано автоматически'
      : event['source'] == 'MANUAL'
      ? 'Добавлено вручную'
      : 'Импортировано из истории';
  final actor = event['actor_name'];
  return actor == null ? source : '$source · $actor';
}

String ratingEventDate(BuildContext context, Object? value) {
  final date = DateTime.tryParse('$value');
  return date == null
      ? '$value'
      : MaterialLocalizations.of(context).formatMediumDate(date);
}

class _LargePassQrScreen extends ConsumerStatefulWidget {
  const _LargePassQrScreen();
  @override
  ConsumerState<_LargePassQrScreen> createState() => _LargePassQrState();
}

class _LargePassQrState extends ConsumerState<_LargePassQrScreen> {
  Timer? timer;
  int ticks = 0;
  bool? lastQrValid;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(accessDataProvider('/workers/me/pass'));
    });
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          (WidgetsBinding.instance.lifecycleState != null &&
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed)) {
        return;
      }
      final data = ref
          .read(accessDataProvider('/workers/me/pass'))
          .asData
          ?.value;
      final valid = data != null && passQrIsValid(data);
      if (lastQrValid != valid) setState(() => lastQrValid = valid);
      if (++ticks % 60 == 0) {
        ref.invalidate(accessDataProvider('/workers/me/pass'));
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = accessDataProvider('/workers/me/pass');
    return Scaffold(
      backgroundColor: AppColors.surfaceContainerLow,
      appBar: AppBar(title: const AppText('QR-код пропуска')),
      body: ref
          .watch(provider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(provider),
                child: const AppText('Қайта жүктеу'),
              ),
            ),
            data: (data) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(
                      '${data['full_name']}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${data['employee_id']}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (passQrIsValid(data))
                      AspectRatio(
                        aspectRatio: 1,
                        child: PassQrImage(data: data),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          children: [
                            Icon(
                              LucideIcons.lock,
                              size: 48,
                              color: AppColors.onSurfaceVariant,
                            ),
                            const SizedBox(height: 16),
                            AppText(
                              data['status'] == 'ACTIVE'
                                  ? 'Срок действия QR истёк. Обновите код.'
                                  : 'Жарамды жұмысқа рұқсат қажет. Әкімшіге хабарласыңыз.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),
                    AppText(
                      'QR екі минут жарамды және бір рет қолданылады.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => ref.invalidate(provider),
                      icon: const Icon(LucideIcons.refreshCw),
                      label: const AppText('Обновить QR-код'),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}
