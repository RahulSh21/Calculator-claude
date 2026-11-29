import 'package:calculator/features/tools/domain/ocr.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('cleanOcrLine', () {
    final cases = {
      '12 x 3': '12×3',
      '12X3 =': '12×3',
      '25 × 4 + 10 = ?': '25 × 4 + 10',
      'Q1. 100 ÷ 4': '100 ÷ 4',
      '3) 7 - 2': '7 - 2',
      'a. 8 + 1': '8 + 1',
      '1O5 + 2': '105 + 2',
      '2l + 3': '21 + 3',
      '45 – 5': '45 - 5',
      '9 : 3': '9 ÷ 3',
      '(2 + 3) x 4': '(2 + 3)×4',
      '√16 + 1': '√16 + 1',
      '1,250 + 750': '1,250 + 750',
      '42': '42',
    };
    for (final MapEntry(key: input, value: expected) in cases.entries) {
      test('"$input" → "$expected"', () {
        expect(cleanOcrLine(input), expected);
      });
    }

    for (final junk in [
      '',
      'Chapter Seven',
      'x + y',
      '+ + 3 ×',
      'Name: ____',
    ]) {
      test('rejects "$junk"', () => expect(cleanOcrLine(junk), isNull));
    }
  });

  test('candidates are de-duplicated and ranked, maths first', () {
    final c = expressionCandidates([
      'Exercise 4.2',
      'Page 12',
      '125 x 8 =',
      '7',
      '125 x 8 =',
      'Solve: 3 + 4',
    ]);
    expect(c.first, '125×8');
    expect(c, isNot(contains('Exercise 4.2')));
    expect(c.where((s) => s == '125×8'), hasLength(1));
    expect(c, contains('7'));
  });

  test('nothing readable → empty', () {
    expect(expressionCandidates(['hello', 'world']), isEmpty);
    expect(expressionCandidates([]), isEmpty);
  });
}
