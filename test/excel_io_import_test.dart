import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:listtodo/utils/excel_io.dart';

void main() {
  group('Excel import parsing', () {
    test('parseRange accepts valid ranges', () {
      final r = ExcelIO.parseRange('2026-01-21 17:21 至 2026-01-21 17:54');
      expect(r, isNotNull);
      expect(r![0]!.year, 2026);
      expect(r[1]!.minute, 54);
    });

    test('parseRange rejects invalid ranges', () {
      final r = ExcelIO.parseRange('invalid range');
      expect(r, isNull);
    });
  });
}
