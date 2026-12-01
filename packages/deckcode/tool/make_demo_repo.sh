#!/bin/bash
# Builds the small demo repo the README screenshots are taken in: a
# pocket-ledger package with one commit and a branch of uncommitted work, so
# the table deals cards from a real diff. Touches nothing outside DIR.
#
#   tool/make_demo_repo.sh DIR
set -euo pipefail
D="${1:?usage: make_demo_repo.sh DIR}/pocket-ledger"
rm -rf "$D"; mkdir -p "$D/lib" "$D/test"; cd "$D"
git init -q -b main; git config user.name "Demo"; git config user.email demo@example.com
cat > lib/money.dart <<'X'
/// An amount of money in minor units (cents), so sums never drift.
class Money {
  final int cents;
  const Money(this.cents);

  factory Money.parse(String text) {
    final value = double.parse(text.replaceAll(',', ''));
    return Money((value * 100).round());
  }

  Money operator +(Money other) => Money(cents + other.cents);
  Money operator -(Money other) => Money(cents - other.cents);

  /// Splits evenly; the leftover cents go to the first shares.
  List<Money> split(int ways) {
    final base = cents ~/ ways;
    final extra = cents % ways;
    return [for (var i = 0; i < ways; i++) Money(base + (i < extra ? 1 : 0))];
  }

  @override
  String toString() => '\$${(cents / 100).toStringAsFixed(2)}';
}
X
cat > lib/ledger.dart <<'X'
import 'money.dart';

class Entry {
  final String label;
  final Money amount;
  final DateTime at;
  const Entry(this.label, this.amount, this.at);
}

class Ledger {
  final _entries = <Entry>[];

  void add(Entry e) => _entries.add(e);

  Money get balance =>
      _entries.fold(const Money(0), (sum, e) => sum + e.amount);

  List<Entry> inMonth(int year, int month) => [
    for (final e in _entries)
      if (e.at.year == year && e.at.month == month) e,
  ];
}
X
cat > test/money_test.dart <<'X'
import 'package:pocket_ledger/money.dart';
import 'package:test/test.dart';

void main() {
  test('parses with thousands separators', () {
    expect(Money.parse('1,250.50').cents, 125050);
  });
}
X
printf 'name: pocket_ledger\nenvironment:\n  sdk: ^3.8.0\ndev_dependencies:\n  test: ^1.25.0\n' > pubspec.yaml
printf '# Pocket Ledger\n\nA tiny ledger that never loses a cent.\n' > README.md
git add -A; git commit -qm "Ledger with integer money"
git checkout -qb fix-rounding
python3 - <<'X'
p='lib/money.dart'; s=open(p).read()
s=s.replace("    final value = double.parse(text.replaceAll(',', ''));\n    return Money((value * 100).round());","    // TODO: handle negative amounts like (12.50)\n    final clean = text.replaceAll(',', '').trim();\n    final parts = clean.split('.');\n    final whole = int.parse(parts[0]);\n    final frac = parts.length > 1 ? parts[1].padRight(2, '0').substring(0, 2) : '00';\n    return Money(whole * 100 + int.parse(frac));")
open(p,'w').write(s)
p='lib/ledger.dart'; s=open(p).read()
s=s.replace("  void add(Entry e) => _entries.add(e);","  void add(Entry e) => _entries.add(e);\n\n  void remove(Entry e) => _entries.remove(e);")
open(p,'w').write(s)
p='test/money_test.dart'; s=open(p).read()
s=s.replace("  });\n}","  });\n\n  test('keeps cents exact', () {\n    expect(Money.parse('0.29').cents, 29);\n  });\n}")
open(p,'w').write(s)
X
echo "$D"
