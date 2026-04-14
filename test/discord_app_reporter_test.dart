import 'package:flutter_test/flutter_test.dart';

import 'package:discord_app_reporter/discord_app_reporter.dart';

void main() {
  test('adds one to input values', () {
    final calculator = Calculator();
    expect(calculator.addOne(2), 3);
    expect(calculator.addOne(-7), -6);
    expect(calculator.addOne(0), 1);
  });
}
