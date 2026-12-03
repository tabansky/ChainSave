import 'package:favourites/core/time/hlc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('HLC encodes fixed width and compares lexicographically', () {
    final a = Hlc(1, 2, 'dev-a');
    final b = Hlc(1, 10, 'dev-a');
    expect(a.text, '0000000000001-000002-dev-a');
    expect(a.text.compareTo(b.text), lessThan(0));
    expect(Hlc.parse(a.text), a);
  });

  test('clock is monotonic when wall time goes backwards', () {
    var now = DateTime.fromMillisecondsSinceEpoch(1000);
    final clock = HlcClock(deviceId: 'd', now: () => now);
    final first = clock.next();
    now = DateTime.fromMillisecondsSinceEpoch(900);
    final second = clock.next();
    expect(second.physicalMs, first.physicalMs);
    expect(second.counter, first.counter + 1);
  });

  test('observe advances past a remote future HLC', () {
    final clock = HlcClock(
      deviceId: 'device-b',
      now: () => DateTime.fromMillisecondsSinceEpoch(1000),
    );
    clock.observe(Hlc(5000, 3, 'device-a').text);
    final next = clock.next();
    expect(next.physicalMs, 5000);
    expect(next.counter, 4);
    expect(next.text.compareTo(Hlc(5000, 3, 'device-a').text), greaterThan(0));
  });

  test('observe ignores an older HLC', () {
    final clock = HlcClock(
      deviceId: 'device-b',
      now: () => DateTime.fromMillisecondsSinceEpoch(5000),
    );
    clock.next();
    clock.observe(Hlc(1000, 9, 'device-a').text);
    expect(clock.next().physicalMs, 5000);
  });

  test('future HLC is rejected by the 10 minute guard', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1000);
    expect(isFuture(Hlc(1000 + 11 * 60 * 1000, 0, 'd'), now), isTrue);
    expect(isFuture(Hlc(1000 + 9 * 60 * 1000, 0, 'd'), now), isFalse);
  });
}
