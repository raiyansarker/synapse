import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/notifications/app_notification.dart';
import '../../core/state/app_state.dart';
import '../../core/state/wallet_refresh.dart';
import '../../core/utils/formatters.dart';

// =============================================================================
// MINIMALIST NOTIFICATIONS PAGE (No Back Button, User Photos on Transfers)
// =============================================================================
class NotificationsPage extends StatefulWidget {
  final bool embedded;

  const NotificationsPage({super.key, this.embedded = false});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  /// The ids this phone has already shown as read. Held in memory and primed at
  /// startup, so the first frame is already right instead of being corrected a
  /// frame later.
  Set<String> get _readIds => readIdsNotifier.value;

  @override
  void initState() {
    super.initState();
    if (!readIdsPrimed) _primeLate();
  }

  /// Only runs if the tab is opened before the startup prime finished. The usual
  /// path already has the answer in memory and paints correctly first try.
  Future<void> _primeLate() async {
    final account = userNotifier.value.virtualAddress;
    if (notificationsNotifier.value.isEmpty && account.isNotEmpty) {
      await primeNotificationsFromCache(account);
    }
    await primeReadIds(account);
    if (mounted) setState(() {});
  }

  void _persistReadIds() =>
      saveReadIds(userNotifier.value.virtualAddress, _readIds);

  void _markAllAsRead(List<_NotificationItem> allItems) {
    setState(() {
      for (final item in allItems) {
        _readIds.add(item.id);
      }
    });
    _persistReadIds();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset =
        MediaQuery.paddingOf(context).bottom + (widget.embedded ? 100 : 20);

    return Scaffold(
      backgroundColor: kWhite,
      appBar: AppBar(
        backgroundColor: kWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false, // No back button
        centerTitle: true,
        title: const Text(
          'Notifications',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          AnimatedBuilder(
            animation: Listenable.merge([
              notificationsNotifier,
              loanNotifier,
              missedSavingsNotifier,
            ]),
            builder: (context, _) {
              final allItems = _buildAllItems();
              return TextButton(
                onPressed: () => _markAllAsRead(allItems),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1D77FF),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: const Text(
                  'Read all',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1D77FF),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: Listenable.merge([
          notificationsNotifier,
          notificationsLoadingNotifier,
          loanNotifier,
          loanDueDateNotifier,
          missedSavingsNotifier,
        ]),
        builder: (context, _) =>
            _buildList(_buildAllItems(), bottomInset: bottomInset),
      ),
    );
  }

  Widget _buildList(
    List<_NotificationItem> items, {
    required double bottomInset,
  }) {
    if (items.isEmpty) {
      // On a first launch there is nothing cached and the bank has not answered
      // yet. Saying "no notifications" there would be a claim the app cannot
      // make, and the rows would then appear under it.
      if (notificationsLoadingNotifier.value) {
        return _NotificationSkeleton(bottomInset: bottomInset);
      }
      return const _EmptyNotificationView();
    }

    final todayItems = items.where((e) => e.section == _Section.today).toList();
    final yesterdayItems = items
        .where((e) => e.section == _Section.yesterday)
        .toList();
    final earlierItems = items
        .where((e) => e.section == _Section.earlier)
        .toList();

    return RefreshIndicator(
      onRefresh: refreshWallet,
      color: const Color(0xFF1D77FF),
      child: ListView(
        padding: EdgeInsets.only(top: 8, bottom: bottomInset),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (todayItems.isNotEmpty) ...[
            const _SectionLabel('Today'),
            ...todayItems.map(_buildRow),
          ],
          if (yesterdayItems.isNotEmpty) ...[
            const _SectionLabel('Yesterday'),
            ...yesterdayItems.map(_buildRow),
          ],
          if (earlierItems.isNotEmpty) ...[
            const _SectionLabel('Earlier'),
            ...earlierItems.map(_buildRow),
          ],
        ],
      ),
    );
  }

  /// Opens the notification itself: what it said, when, and a way through to
  /// the payments. The bank keeps no link from a row to the payment behind it,
  /// so there is nothing finer than this to open.
  void _openNotification(_NotificationItem item) {
    if (!_readIds.contains(item.id)) {
      setState(() => _readIds.add(item.id));
      _persistReadIds();
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 200),
        reverseDuration: Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
      ),
      builder: (_) => _NotificationSheet(item: item),
    );
  }

  Widget _buildRow(_NotificationItem item) {
    final unread = !_readIds.contains(item.id);
    return InkWell(
      // One way on purpose: opening a notification reads it, and it stays read.
      // A payment row goes on to open the payment itself; an alert has nothing
      // behind it, so it stops at being read.
      onTap: () => _openNotification(item),
      // Unread rows sit on a tinted card, so the list reads at a glance without
      // a tab or a separate unread section.
      child: Container(
        color: unread ? const Color(0xFFF0F6FF) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          // Centred, so a message that wraps to two lines keeps the icon and the
          // dot on the row's midline instead of hanging off the first line.
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // The direction of the money, in the same green and red the
            // transaction list already uses for its amounts. Round, like the
            // tile the sheet opens with.
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: item.iconBackground,
                shape: BoxShape.circle,
              ),
              child: Icon(item.icon, size: 20, color: item.iconColor),
            ),
            const SizedBox(width: 14),

            Expanded(
              child: Text(
                item.message,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: unread
                      ? const Color(0xFF0F172A)
                      : const Color(0xFF334155),
                  fontWeight: unread ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),

            // Unread: a dot on the same midline as the icon and the text.
            if (unread) ...[
              const SizedBox(width: 12),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF1D77FF),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// What the list shows: the bank's own rows, plus the two alerts the wallet
  /// raises locally. Nothing is invented — if the bank has recorded no movement,
  /// the list is empty rather than filled with samples.
  List<_NotificationItem> _buildAllItems() {
    final list = <_NotificationItem>[];

    if (loanNotifier.value > 0) {
      final due = loanDueDateNotifier.value;
      list.add(
        _NotificationItem(
          id: 'loan_alert',
          icon: Icons.credit_card_outlined,
          iconColor: const Color(0xFF2563EB),
          iconBackground: const Color(0xFFEFF6FF),
          message: due == null
              ? 'Alerts, Your loan repayment of ${formatMoney(loanNotifier.value)} is currently pending.'
              : 'Alerts, Your loan repayment of ${formatMoney(loanNotifier.value)} will be auto-deducted on ${formatDate(due)}.',
          section: _Section.today,
        ),
      );
    }

    if (missedSavingsNotifier.value) {
      list.add(
        const _NotificationItem(
          id: 'savings_alert',
          icon: Icons.warning_amber_rounded,
          iconColor: Color(0xFFEA580C),
          iconBackground: Color(0xFFFFF7ED),
          message: 'Alerts, Monthly auto-save cut failed. Next deduction will be ৳210.00 with penalty.',
          section: _Section.today,
        ),
      );
    }

    for (final row in notificationsNotifier.value) {
      final visual = _visualFor(row.title);
      list.add(
        _NotificationItem(
          id: row.id,
          icon: visual.icon,
          iconColor: visual.color,
          iconBackground: visual.background,
          message: row.message.isEmpty ? row.title : row.message,
          section: _sectionFor(row.createdAt),
          createdAt: row.createdAt,
        ),
      );
    }

    return list;
  }

  /// The same glyphs the payments list draws for the same two directions, so a
  /// row reads the same whichever screen it is on. Colour still carries the
  /// direction: green for money in, red for money out.
  static ({IconData icon, Color color, Color background}) _visualFor(
    String title,
  ) {
    final text = title.toLowerCase();
    if (text.contains('received') || text.contains('credit')) {
      return (
        icon: Icons.file_download_outlined,
        color: const Color(0xFF059669),
        background: const Color(0xFFECFDF5),
      );
    }
    if (text.contains('sent') || text.contains('debit')) {
      return (
        icon: Icons.file_upload_outlined,
        color: const Color(0xFFE53935),
        background: const Color(0xFFFEF2F2),
      );
    }
    return (
      icon: Icons.notifications_none_rounded,
      color: const Color(0xFF334155),
      background: const Color(0xFFF1F5F9),
    );
  }

  static _Section _sectionFor(DateTime? at) {
    if (at == null) return _Section.earlier;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    if (day == today) return _Section.today;
    final yesterday = today.subtract(const Duration(days: 1));
    if (day == yesterday) return _Section.yesterday;
    return _Section.earlier;
  }
}

// =============================================================================
// SECTION LABEL
// =============================================================================
class _SectionLabel extends StatelessWidget {
  final String title;
  const _SectionLabel(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF64748B),
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON, WHILE THE FIRST READ IS STILL OUT
// =============================================================================
class _NotificationSkeleton extends StatelessWidget {
  final double bottomInset;
  const _NotificationSkeleton({required this.bottomInset});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.only(top: 8, bottom: bottomInset),
      physics: const NeverScrollableScrollPhysics(),
      children: const [
        _SkeletonRow(),
        _SkeletonRow(),
        _SkeletonRow(),
        _SkeletonRow(),
        _SkeletonRow(),
      ],
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  static const BoxDecoration _bar = BoxDecoration(
    color: Color(0xFFE9EEF5),
    borderRadius: BorderRadius.all(Radius.circular(6)),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FractionallySizedBox(
                  widthFactor: 0.72,
                  child: Container(height: 11, decoration: _bar),
                ),
                const SizedBox(height: 9),
                FractionallySizedBox(
                  widthFactor: 0.42,
                  child: Container(height: 9, decoration: _bar),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// MINIMALIST EMPTY NOTIFICATION VIEW
// =============================================================================
class _EmptyNotificationView extends StatelessWidget {
  const _EmptyNotificationView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 130,
            height: 130,
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                ),
                const Icon(
                  Icons.notifications_none_rounded,
                  size: 52,
                  color: Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'No notification yet!',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// NOTIFICATION SHEET
// =============================================================================
class _NotificationSheet extends StatelessWidget {
  final _NotificationItem item;
  const _NotificationSheet({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              Center(
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: item.iconBackground,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(item.icon, size: 24, color: item.iconColor),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                item.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 20),

              Divider(height: 1, color: Colors.grey.shade200),
              const SizedBox(height: 8),

              if (item.when.isNotEmpty)
                _SheetRow(label: 'When', value: item.when),

              const SizedBox(height: 16),
              FilledButton(
                // The payment behind a row has no id on the phone, so the list
                // it appears in is as close as this can get.
                onPressed: () {
                  Navigator.of(context).pop();
                  shellTabIndex.value = 1;
                },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1D77FF),
                  foregroundColor: kWhite,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'View transactions',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  final String label;
  final String value;
  const _SheetRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// DATA TYPES
// =============================================================================
enum _Section { today, yesterday, earlier }

class _NotificationItem {
  final String id;
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String message;
  final _Section section;

  /// When the bank wrote the row. Null on the two alerts the wallet raises
  /// itself, which have no timestamp to show.
  final DateTime? createdAt;

  const _NotificationItem({
    required this.id,
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.message,
    required this.section,
    this.createdAt,
  });

  /// `11/12/2026 · 14:05`, in local time.
  String get when {
    final at = createdAt?.toLocal();
    if (at == null) return '';
    final hour = at.hour.toString().padLeft(2, '0');
    final minute = at.minute.toString().padLeft(2, '0');
    return '${at.day}/${at.month}/${at.year} · $hour:$minute';
  }
}
