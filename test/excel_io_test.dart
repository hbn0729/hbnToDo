import 'package:flutter_test/flutter_test.dart';
import 'package:listtodo/utils/excel_io.dart';

void main() {
  group('minutesFromSecondsCeil', () {
    test('zero seconds -> 1', () {
      expect(ExcelIO.minutesFromSecondsCeil(0), 1);
    });

    test('30 seconds -> 1', () {
      expect(ExcelIO.minutesFromSecondsCeil(30), 1);
    });

    test('61 seconds -> 2', () {
      expect(ExcelIO.minutesFromSecondsCeil(61), 2);
    });

    test('3600+600 seconds -> 70', () {
      expect(ExcelIO.minutesFromSecondsCeil(3600 + 600), 70);
    });
  });
}
