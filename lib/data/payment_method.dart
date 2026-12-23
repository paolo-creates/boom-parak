enum PaymentMethod {
  cash,
  eWallet,
  card,
  bankTransfer,
  unknown;

  static PaymentMethod normalize(String value) {
    final key = value.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    switch (key) {
      case 'cash':
        return cash;
      case 'ewallet':
      case 'gcash':
      case 'maya':
      case 'paymaya':
        return eWallet;
      case 'card':
      case 'creditcard':
      case 'debitcard':
        return card;
      case 'banktransfer':
        return bankTransfer;
      default:
        return unknown;
    }
  }

  // The current checkout RPC accepts cash and other.
  String get databaseValue => this == cash ? 'cash' : 'other';
}

class DrawerPolicy {
  const DrawerPolicy._();
  static bool shouldOpen(PaymentMethod method, {required bool enabled}) {
    switch (method) {
      case PaymentMethod.cash:
        return enabled;
      case PaymentMethod.eWallet:
      case PaymentMethod.card:
      case PaymentMethod.bankTransfer:
      case PaymentMethod.unknown:
        return false;
    }
  }
}
