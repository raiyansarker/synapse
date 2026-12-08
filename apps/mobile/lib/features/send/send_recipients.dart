import '../../core/user/contact.dart';

// =============================================================================
// SEND — RECIPIENT
// =============================================================================
// A recipient is either somebody this bank told us about (a contact, or a handle
// the bank resolved: real name, real photo) or a bare handle we know nothing
// about — someone at another bank, a scanned code, or a typed address.
class SendRecipient {
  final String virtualAddress;
  final String name;

  /// The bank's id for this person, when they are a customer of this bank.
  /// Without it there is no name to show and no photo to fetch.
  final String? userId;

  const SendRecipient({
    required this.virtualAddress,
    required this.name,
    this.userId,
  });

  factory SendRecipient.ofContact(Contact contact) => SendRecipient(
    virtualAddress: contact.virtualAddress,
    name: contact.displayName,
    userId: contact.id,
  );

  bool get isResolved => userId != null && userId!.isNotEmpty;

  String get handle => virtualAddress.split('@').first;

  String get initial => name.isEmpty ? '?' : name[0].toUpperCase();
}

/// Somebody this bank cannot describe: another bank's customer, a scanned code,
/// or a typed address. The handle is all we have, and all we show.
SendRecipient sendRecipientFromCode(String virtualAddress) {
  final normalized = virtualAddress.trim().toLowerCase();
  final handle = normalized.split('@').first;
  return SendRecipient(
    virtualAddress: normalized,
    name: handle.isEmpty ? normalized : handle[0].toUpperCase() + handle.substring(1),
  );
}
