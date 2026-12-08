import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/transactions/bank_transaction.dart';
import 'package:synapse/core/transactions/payment_service.dart';
import 'package:synapse/core/transactions/transaction_history.dart';
import 'package:synapse/models/transaction.dart';

void main() {
  group('the history page', () {
    test('reads both legs and the cursor the bank sent', () {
      final page = TransactionPage.fromJson({
        'items': [
          {
            'transactionId': 'row-1',
            'outgoing': {
              'direction': 'OUTGOING',
              'sva': 'me@brac',
              'rva': 'you@brac',
              'amount': 250.0,
              'status': 'SETTLED',
              'createdAt': '2026-12-08T12:00:00Z',
            },
            'incoming': null,
          },
          {
            'transactionId': 'row-2',
            'outgoing': null,
            'incoming': {
              'direction': 'INCOMING',
              'sva': 'you@brac',
              'rva': 'me@brac',
              'amount': 5.5,
              'status': 'CREDITED',
              'createdAt': '2026-12-08T11:00:00Z',
            },
          },
        ],
        'nextCursor': 'row-2',
      });

      expect(page.items, hasLength(2));
      expect(page.nextCursor, 'row-2');
      expect(page.items.first.isOutgoing, isTrue);
      expect(page.items.last.isOutgoing, isFalse);
    });

    test('has no cursor when the bank has nothing more', () {
      final page = TransactionPage.fromJson({'items': [], 'nextCursor': null});

      expect(page.items, isEmpty);
      expect(page.nextCursor, isNull);
    });

    test('a row arrives as money out and money in, never both ways', () {
      final sent = transactionToRow(
        TransactionPage.fromJson({
          'items': [
            {
              'transactionId': 'row-1',
              'outgoing': {
                'direction': 'OUTGOING',
                'sva': 'me@brac',
                'rva': 'they@brac',
                'amount': 250.0,
                'status': 'SETTLED',
                'createdAt': '2026-12-08T12:00:00Z',
              },
            },
          ],
        }).items.single,
      );
      final received = transactionToRow(
        TransactionPage.fromJson({
          'items': [
            {
              'transactionId': 'row-2',
              'incoming': {
                'direction': 'INCOMING',
                'sva': 'they@brac',
                'rva': 'me@brac',
                'amount': 5.5,
                'status': 'CREDITED',
                'createdAt': '2026-12-08T11:00:00Z',
              },
            },
          ],
        }).items.single,
      );

      expect(sent.title, 'Sent to they');
      expect(sent.amount, -250.0);
      expect(sent.isIncome, isFalse);
      expect(received.title, 'Received from they');
      expect(received.amount, 5.5);
      expect(received.isIncome, isTrue);
      expect(received.subtitle, 'Credited');
    });

    test('only settled money is drawn as a debit', () {
      Tx row(String status) => transactionToRow(
        BankTransaction.fromJson({
          'transactionId': 'row',
          'outgoing': {
            'direction': 'OUTGOING',
            'sva': 'me@brac',
            'rva': 'they@brac',
            'amount': 50.0,
            'status': status,
            'createdAt': '2026-12-08T12:00:00Z',
          },
        }),
      );

      expect(row('SETTLED').tone, TxTone.spent);
      expect(row('SETTLED').amount, -50.0);
      expect(row('DEBITED').tone, TxTone.pending);
      expect(row('PENDING').tone, TxTone.pending);
      expect(row('REVERSED').tone, TxTone.voided);
      expect(row('REVERSED').amount, 50.0);
      expect(row('DECLINED').tone, TxTone.voided);
    });
  });
}
