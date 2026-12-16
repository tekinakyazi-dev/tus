import 'package:flutter_test/flutter_test.dart';
import 'package:tus_defterim/models.dart';

void main() {
  test('Aralıklı tekrar: zayıf konu daha erken gelir', () {
    final now = DateTime.now();
    final normal = Topic(id: 'a', subjectId: 's', title: 'A', reviews: [now]);
    final weak = Topic(id: 'b', subjectId: 's', title: 'B', reviews: [now], level: 1);
    expect(weak.nextDue!.isBefore(normal.nextDue!), isTrue);
  });

  test('Hiç içeriği olmayan konu tekrar listesine girmez', () {
    final t = Topic(id: 'c', subjectId: 's', title: 'C');
    expect(t.isDue, isFalse);
    expect(t.daysSince, isNull);
  });
}
