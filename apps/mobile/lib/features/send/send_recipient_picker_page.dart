import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/user/contact.dart';
import '../../core/utils/virtual_address.dart';
import '../../core/widgets/person_avatar.dart';
import '../qr/qr_scanner_page.dart';
import 'send_page.dart';
import 'send_recipients.dart';

// =============================================================================
// SEND — PICK RECIPIENT
// =============================================================================
// The people here are the bank's: the accounts this one has dealt with, newest
// first, with their own names and photos. A handle that belongs to this bank is
// looked up as it is typed, so sending to somebody new shows who they are; a
// handle at another bank stays a handle, because there is nothing to look up.
class SendRecipientPickerPage extends StatefulWidget {
  final bool isRequest;

  const SendRecipientPickerPage({super.key, this.isRequest = false});

  @override
  State<SendRecipientPickerPage> createState() => _SendRecipientPickerPageState();
}

class _SendRecipientPickerPageState extends State<SendRecipientPickerPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  List<SendRecipient> _contacts = const [];
  bool _loadingContacts = true;

  /// Set when the typed address belongs to this bank.
  SendRecipient? _resolved;
  Timer? _lookupDebounce;
  int _lookupGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  @override
  void dispose() {
    _lookupDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    try {
      final contacts = await sharedContactService.list();
      if (!mounted) return;
      setState(() {
        _contacts = contacts.map(SendRecipient.ofContact).toList();
        _loadingContacts = false;
      });
    } catch (_) {
      // Offline: search and QR still work, the list is just empty.
      if (mounted) setState(() => _loadingContacts = false);
    }
  }

  String get _normalizedQuery => _query.trim().toLowerCase();

  bool get _isAddress => isVirtualAddress(_normalizedQuery);

  List<SendRecipient> get _filtered {
    final q = _normalizedQuery;
    if (q.isEmpty) return _contacts;
    final matches = _contacts.where((r) {
      return r.name.toLowerCase().contains(q) ||
          r.virtualAddress.contains(q) ||
          r.handle.contains(q);
    }).toList();
    final resolved = _resolved;
    if (resolved != null && !matches.any((r) => r.virtualAddress == resolved.virtualAddress)) {
      matches.insert(0, resolved);
    }
    return matches;
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      _resolved = null;
    });
    _lookupDebounce?.cancel();
    final address = value.trim().toLowerCase();
    if (!isVirtualAddress(address)) return;
    if (_contacts.any((r) => r.virtualAddress == address)) return;
    _lookupDebounce = Timer(const Duration(milliseconds: 350), () => _lookup(address));
  }

  /// Asks the bank who this handle is. Nobody, or somebody at another bank, both
  /// come back empty and the screen falls back to the bare address.
  Future<void> _lookup(String address) async {
    final generation = ++_lookupGeneration;
    try {
      final contact = await sharedContactService.lookup(address);
      if (!mounted || generation != _lookupGeneration) return;
      setState(() {
        _resolved = contact == null ? null : SendRecipient.ofContact(contact);
      });
    } catch (_) {
      if (!mounted || generation != _lookupGeneration) return;
      setState(() => _resolved = null);
    }
  }

  Future<void> _openScanner() async {
    final raw = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerPage()),
    );
    if (!mounted || raw == null) return;
    final code = resolvePaymentTarget(raw) ?? raw;
    if (!isVirtualAddress(code)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read a valid payment address from that QR')),
      );
      return;
    }
    _goToAmount(sendRecipientFromCode(code));
  }

  void _clearSearch() {
    _lookupDebounce?.cancel();
    _searchCtrl.clear();
    setState(() {
      _query = '';
      _resolved = null;
    });
  }

  void _goToAmount(SendRecipient recipient) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SendPage(
          recipient: recipient,
          isRequest: widget.isRequest,
        ),
      ),
    );
  }

  Widget _buildBodyContent() {
    if (_loadingContacts && _normalizedQuery.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.4, color: kTextGrey),
        ),
      );
    }

    if (_isAddress && _filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: _CustomAddressButton(
            address: _normalizedQuery,
            isRequest: widget.isRequest,
            onTap: () => _goToAmount(sendRecipientFromCode(_normalizedQuery)),
          ),
        ),
      );
    }

    if (_filtered.isEmpty && _normalizedQuery.isNotEmpty) {
      return _EmptySearchState(query: _query.trim());
    }

    if (_filtered.isEmpty) {
      return const _NoContactsYet();
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      itemCount: _filtered.length,
      separatorBuilder: (context, index) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        final person = _filtered[index];
        return _RecipientTile(
          recipient: person,
          onTap: () => _goToAmount(person),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isRequest ? 'Request Money' : 'Send Money';
    final showQuickActions = _normalizedQuery.isEmpty && _contacts.isNotEmpty;

    return Scaffold(
      backgroundColor: kWhite,
      appBar: AppBar(
        backgroundColor: kWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: kBlack, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(title, style: const TextStyle(color: kBlack, fontWeight: FontWeight.w600, fontSize: 17)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Scan QR',
            onPressed: _openScanner,
            icon: const Icon(Icons.qr_code_scanner_rounded, color: kBlack),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onQueryChanged,
              style: const TextStyle(fontSize: 16, color: kBlack, fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                hintText: 'Search name or @address',
                hintStyle: const TextStyle(color: kTextGrey, fontSize: 16),
                prefixIcon: const Icon(Icons.search_rounded, color: kTextGrey, size: 22),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: _clearSearch,
                        tooltip: 'Clear',
                        icon: const Icon(Icons.cancel_rounded, color: kTextGrey, size: 22),
                      ),
                filled: true,
                fillColor: kBgGrey,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (showQuickActions) _QuickActions(contacts: _contacts, onTap: _goToAmount),
          if (_normalizedQuery.isEmpty || _filtered.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                'People',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: kBlack.withValues(alpha: 0.45),
                  letterSpacing: 0.2,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Expanded(
            child: _buildBodyContent(),
          ),
        ],
      ),
    );
  }
}

/// The handful of people this account deals with, as faces.
class _QuickActions extends StatelessWidget {
  final List<SendRecipient> contacts;
  final void Function(SendRecipient) onTap;

  const _QuickActions({required this.contacts, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final people = contacts.take(8).toList();
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        itemCount: people.length,
        separatorBuilder: (context, index) => const SizedBox(width: 16),
        itemBuilder: (context, index) {
          final person = people[index];
          return SizedBox(
            width: 64,
            child: InkWell(
              onTap: () => onTap(person),
              borderRadius: BorderRadius.circular(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PersonAvatar(
                    userId: person.userId,
                    name: person.name,
                    radius: 26,
                    background: const Color(0xFFEEF2F7),
                    foreground: const Color(0xFF0F172A),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    person.handle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NoContactsYet extends StatelessWidget {
  const _NoContactsYet();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline_rounded, size: 44, color: kTextGrey.withValues(alpha: 0.7)),
            const SizedBox(height: 12),
            const Text(
              'Nobody here yet',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pay somebody at your bank and they show up here, with their photo.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: kTextGrey, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomAddressButton extends StatelessWidget {
  final String address;
  final bool isRequest;
  final VoidCallback onTap;

  const _CustomAddressButton({
    required this.address,
    required this.isRequest,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = isRequest ? 'Request from this address' : 'Send to this address';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.alternate_email_rounded, size: 44, color: kBlack.withValues(alpha: 0.35)),
        const SizedBox(height: 16),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          address,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: kTextGrey, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: kBlack,
              foregroundColor: kWhite,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                SizedBox(width: 6),
                Icon(Icons.arrow_forward_rounded, size: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptySearchState extends StatelessWidget {
  final String query;

  const _EmptySearchState({required this.query});

  @override
  Widget build(BuildContext context) {
    final hint = isVirtualAddress(query.toLowerCase())
        ? null
        : 'Use format username@bank (e.g. raiyan@ucb)';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_search_rounded, size: 48, color: kTextGrey.withValues(alpha: 0.7)),
            const SizedBox(height: 12),
            Text(
              'No matches for “$query”',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
            ),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(
                hint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: kTextGrey, height: 1.35),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecipientTile extends StatelessWidget {
  final SendRecipient recipient;
  final VoidCallback onTap;

  const _RecipientTile({required this.recipient, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              PersonAvatar(
                userId: recipient.userId,
                name: recipient.name,
                radius: 26,
                background: const Color(0xFFEEF2F7),
                foreground: const Color(0xFF0F172A),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipient.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      recipient.virtualAddress,
                      style: const TextStyle(fontSize: 14, color: kTextGrey),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: kTextGrey),
            ],
          ),
        ),
      ),
    );
  }
}
