// =============================================================================
// BANK TRANSACTION
// =============================================================================
// `GET /api/transactions/{idempotencyKey}` answers one payment as its two legs:
//
//   {"idempotencyKey":"…",
//    "outgoing":{"direction":"OUTGOING","sva":"a@brac","rva":"b@brac",
//                "amount":250.00,"status":"SETTLED",
//                "createdAt":"…","updatedAt":"…"},
//    "incoming":{…} | null}
//
// A bank only holds the leg that touched one of its own accounts, so one side is
// usually null: the payer's bank answers the outgoing leg, the payee's bank the
// incoming one.
enum PaymentStatus {
  pending,
  debited,
  reversed,
  settled,
  credited,
  unknown;

  static PaymentStatus parse(Object? raw) => switch ('$raw') {
    'PENDING' => PaymentStatus.pending,
    'DEBITED' => PaymentStatus.debited,
    'REVERSED' => PaymentStatus.reversed,
    'SETTLED' => PaymentStatus.settled,
    'CREDITED' => PaymentStatus.credited,
    _ => PaymentStatus.unknown,
  };

  String get label => switch (this) {
    PaymentStatus.pending => 'Pending',
    PaymentStatus.debited => 'Debited',
    PaymentStatus.reversed => 'Reversed',
    PaymentStatus.settled => 'Settled',
    PaymentStatus.credited => 'Credited',
    PaymentStatus.unknown => 'Unknown',
  };

  /// Money left the account and never arrived: the only state worth a warning.
  bool get isBad => this == PaymentStatus.reversed;
}

class Participation {
  final bool outgoing;
  final String sva;
  final String rva;
  final double amount;
  final PaymentStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Participation({
    required this.outgoing,
    required this.sva,
    required this.rva,
    required this.amount,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  /// `mySide` is the caller's virtual address; the counterparty is the other end.
  String counterpartyFor(String? mySide) {
    if (mySide == null || mySide.isEmpty) return outgoing ? rva : sva;
    return mySide == sva ? rva : sva;
  }

  factory Participation.fromJson(Object? json) {
    final map = (json is Map) ? json : const {};
    return Participation(
      outgoing: '${map['direction']}' == 'OUTGOING',
      sva: '${map['sva'] ?? ''}',
      rva: '${map['rva'] ?? ''}',
      amount: switch (map['amount']) {
        num n => n.toDouble(),
        String s => double.tryParse(s) ?? 0,
        _ => 0,
      },
      status: PaymentStatus.parse(map['status']),
      createdAt: DateTime.tryParse('${map['createdAt']}'),
      updatedAt: DateTime.tryParse('${map['updatedAt']}'),
    );
  }
}

class BankTransaction {
  final String idempotencyKey;

  /// The leg held by the bank that answered. Exactly one is normally present.
  final Participation? outgoing;
  final Participation? incoming;

  const BankTransaction({
    required this.idempotencyKey,
    this.outgoing,
    this.incoming,
  });

  Participation? get leg => outgoing ?? incoming;

  bool get isOutgoing => outgoing != null;

  double get amount => leg?.amount ?? 0;

  PaymentStatus get status => leg?.status ?? PaymentStatus.unknown;

  factory BankTransaction.fromJson(Object? json) {
    final map = (json is Map) ? json : const {};
    return BankTransaction(
      idempotencyKey: '${map['idempotencyKey'] ?? ''}',
      outgoing: map['outgoing'] is Map
          ? Participation.fromJson(map['outgoing'])
          : null,
      incoming: map['incoming'] is Map
          ? Participation.fromJson(map['incoming'])
          : null,
    );
  }

  /// A payment is only meaningful once a key identifies it.
  bool get isKnown => idempotencyKey.isNotEmpty && leg != null;

  static final RegExp keyPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Whether a row's id can even be an idempotency key: the seeded demo rows use
  /// `TX-10482`, which no bank would ever resolve.
  static bool looksLikeKey(String id) => keyPattern.hasMatch(id);
}
