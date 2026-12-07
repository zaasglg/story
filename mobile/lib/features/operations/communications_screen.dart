import 'voice_recorder_sheet.dart';

import 'package:m1917/core/widgets/lazy_record_list.dart';

import '../../core/widgets/lazy_load_footer.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../core/localization/localized_widgets.dart';
import '../../core/localization/translations.dart';

import 'dart:math';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/auth_repository.dart';
import 'work_screen.dart';
import 'chat_live_connection.dart';
import 'chat_message_bubble.dart';
import '../../app/navigation_keys.dart';

class CommunicationsScreen extends ConsumerWidget {
  const CommunicationsScreen({
    required this.notifications,
    this.canOpenManager = false,
    super.key,
  });
  final bool notifications;
  final bool canOpenManager;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!notifications) return const _ChatsList();
    final path = notifications ? '/me/notifications' : '/chats';
    final provider = workDaysProvider(path);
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
          data: (rows) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(provider);
              await ref.read(provider.future);
            },
            child: LazyRecordList(
              physics: const AlwaysScrollableScrollPhysics(),
              header: [
                if (!notifications && canOpenManager)
                  ListTile(
                    leading: const Icon(LucideIcons.user),
                    title: const AppText('Мастермен чат'),
                    onTap: () async {
                      try {
                        final response = await ref
                            .read(apiClientProvider)
                            .dio
                            .post<Map<String, dynamic>>('/chats/manager');
                        ref.invalidate(provider);
                        if (context.mounted) {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ChatMessagesScreen(
                                threadId: response.data!['id'] as String,
                              ),
                            ),
                          );
                        }
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: AppText(
                                'Мастер тағайындалмаған немесе байланыс қолжетімсіз',
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                if (rows.isEmpty)
                  const ListTile(title: AppText('Әзірге хабарламалар жоқ')),
              ],
              footer: [],
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                return ListTile(
                  leading: Icon(
                    notifications
                        ? (row['read_at'] == null
                              ? LucideIcons.bellRing
                              : LucideIcons.bell)
                        : LucideIcons.messageCircle,
                  ),
                  title: notifications
                      ? Text(row['title'] as String)
                      : AppText(
                          row['key'] == 'GENERAL' ? 'Жалпы чат' : 'Жеке чат',
                        ),
                  subtitle: notifications ? Text(row['body'] as String) : null,
                  onTap: () async {
                    if (notifications) {
                      try {
                        await ref
                            .read(apiClientProvider)
                            .dio
                            .post<void>('/me/notifications/${row['id']}/read');
                        ref.invalidate(provider);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: AppText('Қайта көріңіз')),
                          );
                        }
                      }
                    } else {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ChatMessagesScreen(
                            threadId: row['id'] as String,
                            readOnly: row['can_write'] == false,
                          ),
                        ),
                      );
                    }
                  },
                );
              },
            ),
          ),
        );
  }
}

String _chatRole(BuildContext context, dynamic role) =>
    tr(context, switch (role) {
      'WORKER' => 'Работник',
      'MASTER' => 'Мастер',
      'ADMIN' => 'Администратор',
      'BOSS' => 'Руководитель',
      _ => '',
    });

String _chatName(BuildContext context, Map<String, dynamic> row) =>
    row['key'] == 'GENERAL'
    ? tr(context, 'Жалпы чат')
    : (row['peer_name'] as String? ?? tr(context, 'Пользователь'));

class _ChatsList extends ConsumerStatefulWidget {
  const _ChatsList();
  @override
  ConsumerState<_ChatsList> createState() => _ChatsListState();
}

class _ChatsListState extends ConsumerState<_ChatsList> {
  String query = '';
  Timer? poller;

  @override
  void initState() {
    super.initState();
    poller = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted &&
          TickerMode.valuesOf(context).enabled &&
          ModalRoute.of(context)?.isCurrent == true &&
          (WidgetsBinding.instance.lifecycleState == null ||
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed)) {
        ref.invalidate(workDaysProvider('/chats'));
      }
    });
  }

  @override
  void dispose() {
    poller?.cancel();
    super.dispose();
  }

  Future<void> openChat(Map<String, dynamic> row) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatMessagesScreen(
          threadId: row['id'] as String,
          title: _chatName(context, row),
          role: row['peer_role'] as String?,
          readOnly: row['can_write'] == false,
        ),
      ),
    );
    if (mounted) ref.invalidate(workDaysProvider('/chats'));
  }

  Future<void> newChat() async {
    final row = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const _ChatContacts()),
    );
    if (!mounted || row == null) return;
    ref.invalidate(workDaysProvider('/chats'));
    await openChat(row);
  }

  // Future<void> newColumn() async {
  //   final row = await Navigator.of(context).
  // }

  @override
  Widget build(BuildContext context) {
    final provider = workDaysProvider('/chats');
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: tr(context, 'Поиск чатов'),
                    prefixIcon: const Icon(LucideIcons.search),
                  ),
                  onChanged: (value) => setState(() => query = value),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: tr(context, 'Новый чат'),
                onPressed: newChat,
                icon: Icon(LucideIcons.squarePen, color: AppColors.primary),
              ),
            ],
          ),
        ),
        Expanded(
          child: ref
              .watch(provider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: TextButton(
                    onPressed: () => ref.invalidate(provider),
                    child: const AppText('Қайта жүктеу'),
                  ),
                ),
                data: (rows) {
                  final visible = rows
                      .where(
                        (row) => _chatName(
                          context,
                          row,
                        ).toLowerCase().contains(query.trim().toLowerCase()),
                      )
                      .toList();
                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(provider.future),
                    child: LazyRecordList(
                      physics: const AlwaysScrollableScrollPhysics(),
                      header: [
                        if (visible.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: AppText(
                              query.isEmpty
                                  ? 'Нажмите на карандаш, чтобы начать переписку'
                                  : 'Ничего не найдено',
                              textAlign: TextAlign.center,
                            ),
                          ),
                      ],
                      footer: [],
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final row = visible[index];
                        return _ChatPreview(
                          row: row,
                          onTap: () => openChat(row),
                        );
                      },
                    ),
                  );
                },
              ),
        ),
      ],
    );
  }
}

class _ChatPreview extends StatelessWidget {
  const _ChatPreview({required this.row, required this.onTap});

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = _chatName(context, row);
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    final initials = words.take(2).map((word) => word.characters.first).join();
    final preview = row['last_message'] as String?;
    return Material(
      color: colors.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: row['key'] == 'GENERAL'
                        ? const Icon(LucideIcons.users, size: 22)
                        : Text(
                            initials,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (row['last_message_at'] != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                _chatTime(row['last_message_at'] as String),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          preview == null || preview.isEmpty
                              ? _chatRole(context, row['peer_role'])
                              : preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 62, top: 14),
                child: Divider(
                  height: 1,
                  color: colors.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _chatTime(String value) {
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return '';
  final now = DateTime.now();
  return date.year == now.year && date.month == now.month && date.day == now.day
      ? '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}'
      : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}';
}

class _ChatContacts extends ConsumerStatefulWidget {
  const _ChatContacts();
  @override
  ConsumerState<_ChatContacts> createState() => _ChatContactsState();
}

class _ChatContactsState extends ConsumerState<_ChatContacts> {
  Timer? debounce;
  String query = '';
  int page = 0;
  bool opening = false;
  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  Future<void> choose(Map<String, dynamic> contact) async {
    if (opening) return;
    setState(() => opening = true);
    try {
      final response = await ref
          .read(apiClientProvider)
          .dio
          .post<Map<String, dynamic>>('/chats/direct/${contact['id']}');
      if (mounted) Navigator.pop(context, response.data);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('Не удалось открыть чат')),
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paths = [
      for (var i = 0; i <= page; i++)
        '/chats/contacts?q=${Uri.encodeQueryComponent(query)}&offset=${i * 50}&limit=50',
    ];
    final pages = [for (final path in paths) ref.watch(workDaysProvider(path))];
    final value = pages.first.whenData(
      (_) => mergeLazyRecords(pages.map((page) => page.asData?.value ?? [])),
    );
    final last = pages.last;
    final provider = workDaysProvider(paths.first);
    return Scaffold(
      appBar: AppBar(title: const AppText('Новый чат')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: tr(context, 'Поиск по имени'),
                prefixIcon: const Icon(LucideIcons.search),
              ),
              onChanged: (value) {
                debounce?.cancel();
                debounce = Timer(const Duration(milliseconds: 300), () {
                  if (mounted) {
                    setState(() {
                      query = value;
                      page = 0;
                    });
                  }
                });
              },
            ),
          ),
          if (opening) const LinearProgressIndicator(),
          Expanded(
            child: value.when(
              skipError: false,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(provider),
                  child: const AppText('Қайта жүктеу'),
                ),
              ),
              data: (contacts) => ListView.builder(
                key: ValueKey(query),
                itemCount: (contacts.isEmpty ? 1 : contacts.length) + 1,
                itemBuilder: (_, index) {
                  if (index == (contacts.isEmpty ? 1 : contacts.length)) {
                    return LazyLoadFooter(
                      loading: last.isLoading,
                      hasMore: last.asData?.value.length == 50,
                      failed: last.hasError,
                      onLoadMore: () => setState(() => page++),
                      onRetry: () =>
                          ref.invalidate(workDaysProvider(paths.last)),
                    );
                  }
                  if (contacts.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: AppText(
                        'Ничего не найдено',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  final contact = contacts[index];
                  return ListTile(
                    leading: const CircleAvatar(child: Icon(LucideIcons.user)),
                    title: Text(contact['full_name'] as String),
                    subtitle: Text(_chatRole(context, contact['role'])),
                    enabled: !opening,
                    onTap: () => choose(contact),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ChatMessagesScreen extends ConsumerStatefulWidget {
  const ChatMessagesScreen({
    required this.threadId,
    this.title,
    this.role,
    this.readOnly = false,
    super.key,
  });
  final String threadId;
  final String? title;
  final String? role;
  final bool readOnly;

  @override
  ConsumerState<ChatMessagesScreen> createState() => _ChatMessagesScreenState();
}

class _ChatMessagesScreenState extends ConsumerState<ChatMessagesScreen>
    with WidgetsBindingObserver, RouteAware {
  final input = TextEditingController();
  bool sending = false;
  String? pendingId;
  String? pendingBody;
  Timer? _poller;
  ChatLiveConnection? _live;
  bool _refreshing = false;
  bool _refreshAgain = false;
  int _reconcileTicks = 0;
  bool _foreground = true;
  bool _loadingOlder = false;
  bool _olderFailed = false;
  bool _hasOlder = true;
  final List<Map<String, dynamic>> _older = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) chatRouteObserver.subscribe(this, route);
  }

  @override
  void didPushNext() => _live?.stop();

  @override
  void didPopNext() {
    if (_foreground) {
      _live?.start();
      unawaited(_refreshMessages());
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    final client = ref.read(apiClientProvider);
    _live = ChatLiveConnection(
      uri: chatSocketUri(client.dio.options.baseUrl, widget.threadId),
      accessToken: () async {
        if (await ref.read(tokenStorageProvider).read() == null) return null;
        // HTTP interceptor refreshes expired access tokens before a reconnect.
        await client.dio.get<Map<String, dynamic>>('/me');
        return (await ref.read(tokenStorageProvider).read())?.accessToken;
      },
      onChanged: () => unawaited(_refreshMessages()),
    );
    if (_foreground) _live!.start();
    _poller = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted ||
          !_foreground ||
          ModalRoute.of(context)?.isCurrent != true) {
        _live?.stop();
        return;
      }
      _live?.start();
      // Reconcile occasionally even when the lossy Pub/Sub connection is healthy.
      if (_live?.connected != true || ++_reconcileTicks >= 6) {
        _reconcileTicks = 0;
        unawaited(_refreshMessages());
      }
    });
  }

  Future<void> _refreshMessages() async {
    if (!mounted || !_foreground || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _refreshAgain = true;
    if (_refreshing) return;
    _refreshing = true;
    try {
      while (_refreshAgain && mounted && _foreground) {
        _refreshAgain = false;
        final provider = workDaysProvider('/chats/${widget.threadId}/messages');
        ref.invalidate(provider);
        try {
          await ref.read(provider.future);
        } catch (_) {
          // The existing message view exposes API errors and a retry action.
        }
      }
    } finally {
      _refreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _live?.start();
      unawaited(_refreshMessages());
    } else {
      _live?.stop();
    }
  }

  Future<void> _loadOlder(String anchorId) async {
    if (_loadingOlder) return;
    setState(() {
      _loadingOlder = true;
      _olderFailed = false;
    });
    try {
      final response = await ref
          .read(apiClientProvider)
          .dio
          .get<List<dynamic>>(
            '/chats/${widget.threadId}/messages',
            queryParameters: {'before_id': anchorId, 'limit': 50},
          );
      if (!mounted) return;
      final rows = response.data!.cast<Map<String, dynamic>>();
      setState(() {
        _older.addAll(rows);
        _hasOlder = rows.length == 50;
      });
    } catch (_) {
      if (mounted) setState(() => _olderFailed = true);
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  Widget _messageList(List<Map<String, dynamic>> latest) {
    if (latest.length == 50 &&
        _older.isNotEmpty &&
        !latest.any((row) => _older.any((old) => old['id'] == row['id']))) {
      // Reset after a large offline gap so older-page pagination fills that gap.
      _older.clear();
      _hasOlder = true;
    }
    final byId = <String, Map<String, dynamic>>{};
    for (final row in [..._older, ...latest]) {
      byId[row['id'] as String] = row;
    }
    _older
      ..clear()
      ..addAll(byId.values);
    final rows = byId.values.toList()
      ..sort((a, b) {
        final date = DateTime.parse(b['created_at'] as String)
            .compareTo(DateTime.parse(a['created_at'] as String));
        return date != 0
            ? date
            : (a['id'] as String).compareTo(b['id'] as String);
      });
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: rows.isEmpty ? 1 : rows.length + 1,
      findChildIndexCallback: (key) {
        if (key is! ValueKey<String>) return null;
        final index = rows.indexWhere((row) => row['id'] == key.value);
        return index < 0 ? null : index;
      },
      itemBuilder: (context, i) {
        if (rows.isEmpty) {
          return const ListTile(title: AppText('Әзірге хабарламалар жоқ'));
        }
        if (i == rows.length) {
          return LazyLoadFooter(
            loading: _loadingOlder,
            hasMore: _hasOlder && rows.length >= 50,
            failed: _olderFailed,
            onLoadMore: () => _loadOlder(rows.last['id'] as String),
            onRetry: () => _loadOlder(rows.last['id'] as String),
          );
        }
        return Column(
          key: ValueKey(rows[i]['id']),
          mainAxisSize: MainAxisSize.min,
          children: [
            ChatMessageBubble(key: ValueKey(rows[i]['id']), message: rows[i]),
            if (i == rows.length - 1 ||
                _messageDate(rows[i]) != _messageDate(rows[i + 1]))
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.outlineVariant,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    MaterialLocalizations.of(context).formatMediumDate(
                      DateTime.parse(rows[i]['created_at'] as String).toLocal(),
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  DateTime _messageDate(Map<String, dynamic> row) {
    final date = DateTime.parse(row['created_at'] as String).toLocal();
    return DateTime(date.year, date.month, date.day);
  }

  @override
  void dispose() {
    _poller?.cancel();
    _live?.stop();
    chatRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final body = input.text.trim();
    if (body.isEmpty || sending) return;
    if (pendingBody != body) {
      pendingId = List.generate(
        16,
        (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      pendingBody = body;
    }
    setState(() => sending = true);
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post<void>(
            '/chats/${widget.threadId}/messages',
            data: {'client_message_id': pendingId, 'body': body},
          );
      if (mounted) {
        ref.invalidate(workDaysProvider('/chats/${widget.threadId}/messages'));
        ref.invalidate(workDaysProvider('/chats'));
        input.clear();
        pendingId = null;
        pendingBody = null;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText('Хабарлама жіберілмеді. Қайта көріңіз.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = workDaysProvider('/chats/${widget.threadId}/messages');
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              widget.title ?? tr(context, 'Чат'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (widget.role != null)
              Text(
                _chatRole(context, widget.role),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: tr(context, 'Жаңарту'),
            onPressed: () => ref.invalidate(provider),
            icon: const Icon(LucideIcons.refreshCw),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ref
                .watch(provider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: TextButton(
                      onPressed: () => ref.invalidate(provider),
                      child: const AppText('Қайта жүктеу'),
                    ),
                  ),
                  data: _messageList,
                ),
          ),
          if (widget.readOnly)
            Container(
              width: double.infinity,
              color: AppColors.surfaceContainerLow,
              padding: const EdgeInsets.all(16),
              child: SafeArea(
                top: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(LucideIcons.lockKeyhole, size: 18),
                    const SizedBox(width: 8),
                    AppText(
                      'Только для чтения',
                      style: TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              color: AppColors.surfaceContainerLow,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: input,
                          maxLength: 5000,
                          decoration: InputDecoration(
                            hintText: 'Хабарлама',
                            counterText: '',
                            filled: true,

                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ).localized(context),
                          minLines: 1,
                          maxLines: 5,
                          onSubmitted: (_) => send(),
                        ),
                      ),
                      VoiceRecordButton(
                        threadId: widget.threadId,
                        onSent: () {
                          if (!mounted) return;
                          ref.invalidate(
                            workDaysProvider(
                              '/chats/${widget.threadId}/messages',
                            ),
                          );
                          ref.invalidate(workDaysProvider('/chats'));
                        },
                      ),
                      IconButton(
                        style: IconButton.styleFrom(),
                        tooltip: tr(context, 'Жіберу'),
                        onPressed: sending ? null : send,
                        icon: const Icon(LucideIcons.send),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
