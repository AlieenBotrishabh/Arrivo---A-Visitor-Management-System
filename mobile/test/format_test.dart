import 'package:arrivo/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats the host reply countdown', () {
    expect(formatCountdown(300), '5:00');
    expect(formatCountdown(65), '1:05');
    expect(formatCountdown(0), '0:00');
    expect(formatCountdown(-10), '0:00');
  });

  test('turns API values into readable text', () {
    expect(humanize('PENDING_APPROVAL'), 'Pending approval');
    expect(initials('Priya Sharma'), 'PS');
    expect(formatMinutes(480), '8 min');
    expect(formatMinutes(null), '–');
  });

  test('formats dates for the API', () {
    expect(toApiDate(DateTime(2026, 11, 27, 9, 5)), '2026-11-27T09:05:00');
    expect(formatTime(DateTime(2026, 11, 27, 14, 5)), '2:05 PM');
  });
}
