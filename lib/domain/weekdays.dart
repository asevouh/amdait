/// A set of ISO weekdays packed into a bit mask (Monday is bit 0).
class Weekdays {
  const Weekdays(this.mask);

  factory Weekdays.of(Iterable<int> days) =>
      Weekdays(days.fold(0, (mask, day) => mask | (1 << (day - 1))));

  static const int everyDayMask = 0x7F;
  static const Weekdays everyDay = Weekdays(everyDayMask);

  final int mask;

  bool contains(int weekday) => mask & (1 << (weekday - 1)) != 0;
  bool get isEveryDay => mask == everyDayMask;
  bool get isEmpty => mask == 0;

  Weekdays toggled(int weekday) => Weekdays(mask ^ (1 << (weekday - 1)));

  @override
  bool operator ==(Object other) => other is Weekdays && other.mask == mask;

  @override
  int get hashCode => mask.hashCode;
}
