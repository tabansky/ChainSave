class Hlc {
  const Hlc(this.physicalMs, this.counter, this.deviceId);

  factory Hlc.parse(String value) {
    if (value.length < 21 || value[13] != '-' || value[20] != '-') {
      throw FormatException('Invalid HLC', value);
    }
    return Hlc(
      int.parse(value.substring(0, 13)),
      int.parse(value.substring(14, 20)),
      value.substring(21),
    );
  }

  final int physicalMs;
  final int counter;
  final String deviceId;

  String get text =>
      '${physicalMs.toString().padLeft(13, '0')}-'
      '${counter.toString().padLeft(6, '0')}-$deviceId';

  @override
  bool operator ==(Object other) =>
      other is Hlc && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => text;
}

class HlcClock {
  HlcClock({required this.deviceId, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final String deviceId;
  final DateTime Function() _now;
  Hlc? _last;

  Hlc next() {
    final nowMs = _now().millisecondsSinceEpoch;
    final last = _last;
    final physical = last == null || nowMs > last.physicalMs
        ? nowMs
        : last.physicalMs;
    final counter =
        last != null && physical == last.physicalMs ? last.counter + 1 : 0;
    final hlc = Hlc(physical, counter, deviceId);
    _last = hlc;
    return hlc;
  }

  /// Records a remote HLC so the next local edit sorts after it.
  void observeHlc(Hlc hlc) {
    final last = _last;
    if (last == null ||
        hlc.physicalMs > last.physicalMs ||
        (hlc.physicalMs == last.physicalMs && hlc.counter > last.counter)) {
      _last = Hlc(hlc.physicalMs, hlc.counter, deviceId);
    }
  }

  void observe(String value) => observeHlc(Hlc.parse(value));
}

bool isFuture(
  Hlc hlc,
  DateTime now, {
  Duration tolerance = const Duration(minutes: 10),
}) =>
    hlc.physicalMs > now.millisecondsSinceEpoch + tolerance.inMilliseconds;
