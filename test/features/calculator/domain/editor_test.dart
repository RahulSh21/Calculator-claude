import 'package:calculator/features/calculator/domain/expression/editor.dart';
import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/expression/tokens.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:flutter_test/flutter_test.dart';

typedef E = ExpressionEditor;

/// Applies a sequence of key presses written compactly.
List<String> keys(String sequence, [List<String> start = const []]) {
  var t = start;
  for (final k in sequence.split(' ')) {
    t = switch (k) {
      '.' => E.decimalPoint(t),
      'EXP' => E.exponent(t),
      '±' => E.toggleSign(t),
      '⌫' => E.backspace(t),
      'C' => E.clearEntry(t),
      '()' => E.smartParen(t),
      ')' => E.close(t),
      '(' || 'π' || 'e' || 'sin(' => E.operandStart(t, k),
      _ when Tok.binary.contains(k) => E.binary(t, k),
      _ when Tok.postfix.contains(k) => E.postfix(t, k),
      _ => k.split('').fold(t, (acc, d) => E.digit(acc, int.parse(d))),
    };
  }
  return t;
}

void main() {
  group('numbers', () {
    test('digits join into one token', () {
      expect(keys('1 2 3'), ['123']);
    });
    test('leading zero is replaced', () {
      expect(keys('0 5'), ['5']);
      expect(keys('0 . 5'), ['0.5']);
    });
    test('decimal point starts 0. and only once', () {
      expect(keys('.'), ['0.']);
      expect(keys('1 . . 2'), ['1.2']);
      expect(keys('2 + .'), ['2', '+', '0.']);
    });
    test('exponent entry', () {
      expect(keys('1 . 5 EXP 3'), ['1.5E3']);
      expect(keys('5 . EXP'), ['5E']);
      expect(keys('2 EXP − 4'), ['2E-4']);
      expect(keys('2 EXP 0 5'), ['2E5']);
      expect(keys('2 EXP − 0 5'), ['2E-5']);
      expect(keys('2 EXP EXP'), ['2E']);
      expect(keys('2 EXP .'), ['2E']);
      expect(keys('EXP'), <String>[]);
      expect(keys('2 EXP π'), ['2E'], reason: 'needs exponent digits first');
    });
    test('number length is capped', () {
      final t = keys('1' * 60);
      expect(t.single.length, E.maxNumberLength);
    });
  });

  group('operators', () {
    test('binary operator after operand', () {
      expect(keys('2 + 3'), ['2', '+', '3']);
    });
    test('operator replaces previous operator', () {
      expect(keys('2 + ×'), ['2', '×']);
      expect(keys('2 × − +'), ['2', '+'], reason: 'drops unary minus too');
    });
    test('minus after × is unary', () {
      expect(keys('2 × −'), ['2', '×', '−']);
      expect(keys('2 − −'), ['2', '−']);
      expect(keys('2 + −'), ['2', '−']);
    });
    test('only minus can start an expression or group', () {
      expect(keys('×'), <String>[]);
      expect(keys('−'), ['−']);
      expect(keys('( ×'), ['(']);
      expect(keys('( −'), ['(', '−']);
      expect(keys('sin( +'), ['sin(']);
    });
    test('replacing the only operator in a group keeps minus', () {
      expect(keys('− +'), <String>[]);
      expect(keys('( − ×'), ['(']);
      expect(keys('( − −'), ['(', '−']);
    });
    test('operator not accepted after an incomplete number', () {
      expect(keys('2 EXP +'), ['2E']);
    });
    test('postfix needs an operand', () {
      expect(keys('%'), <String>[]);
      expect(keys('5 %'), ['5', '%']);
      expect(keys('5 + !'), ['5', '+']);
      expect(keys('5 ! ²'), ['5', '!', '²']);
    });
  });

  group('parentheses', () {
    test('smart paren opens then closes', () {
      expect(keys('() 2 + 3 ()'), ['(', '2', '+', '3', ')']);
    });
    test('smart paren opens after operator', () {
      expect(keys('2 × ()'), ['2', '×', '(']);
    });
    test('smart paren after operand with nothing open multiplies', () {
      expect(keys('2 ()'), ['2', '(']);
    });
    test('close needs an open group and an operand', () {
      expect(keys(')'), <String>[]);
      expect(keys('( )'), ['(']);
      expect(keys('sin( 3 0 )'), ['sin(', '30', ')']);
      expect(keys('sin( 3 0 ) )'), ['sin(', '30', ')']);
    });
    test('auto close', () {
      expect(E.autoClose(keys('sin( ( 3')), ['sin(', '(', '3', ')', ')']);
      expect(E.autoClose(keys('2')), ['2']);
    });
    test('open groups count', () {
      expect(E.openGroups(keys('sin( ( 3 )')), 1);
    });
  });

  group('sign toggle', () {
    test('wraps the current number in a closed group, and unwraps it', () {
      expect(keys('5 ±'), ['(', '−', '5', ')']);
      expect(keys('5 ± ±'), ['5']);
      expect(keys('2 + 5 ±'), ['2', '+', '(', '−', '5', ')']);
    });
    test('keeps typing inside the group', () {
      expect(keys('5 ± 6'), ['(', '−', '56', ')']);
      expect(keys('5 ± . 2'), ['(', '−', '5.2', ')']);
      expect(keys('5 ± EXP − 3'), ['(', '−', '5E-3', ')']);
    });
    test('with no number it starts (−0) and the next digit replaces 0', () {
      expect(keys('±'), ['(', '−', '0', ')']);
      expect(keys('± 7'), ['(', '−', '7', ')']);
      expect(keys('2 × ± 3'), ['2', '×', '(', '−', '3', ')']);
      expect(keys('± .'), ['(', '−', '0.', ')']);
    });
    test('operators and postfix continue after the group', () {
      expect(keys('5 ± + 1'), ['(', '−', '5', ')', '+', '1']);
      expect(keys('5 ± ²'), ['(', '−', '5', ')', '²']);
    });
    test('incomplete exponent inside the group blocks operators', () {
      expect(keys('5 ± EXP +'), ['(', '−', '5E', ')']);
      expect(keys('5 ± EXP %'), ['(', '−', '5E', ')']);
      expect(keys('5 ± EXP π'), ['(', '−', '5E', ')']);
    });
    test('backspace edits inside, then removes the group', () {
      expect(keys('5 6 ± ⌫'), ['(', '−', '5', ')']);
      expect(keys('5 6 ± ⌫ ⌫'), <String>[]);
      expect(keys('2 + 5 ± ⌫'), ['2', '+']);
    });
    test('C clears the whole negative number', () {
      expect(keys('2 + 5 6 ± C'), ['2', '+']);
    });
    test('ignored after another closed operand', () {
      expect(keys('( 2 ) ±'), ['(', '2', ')']);
      expect(keys('π ±'), ['π']);
    });
    test('works on stored values (not editable inside)', () {
      final v = valueToken(Value.fromInt(7));
      final wrapped = E.toggleSign([v]);
      expect(wrapped, ['(', '−', v, ')']);
      expect(E.toggleSign(wrapped), [v]);
      expect(E.digit(wrapped, 1), [...wrapped, '1']);
    });
    test('editing state', () {
      expect(E.isEditingNumber(keys('5 ±')), isTrue);
      expect(E.isEditingNumber(keys('5')), isTrue);
      expect(E.isEditingNumber(keys('5 +')), isFalse);
      expect(E.isEditingNumber(const []), isFalse);
    });
  });

  group('deleting', () {
    test('backspace removes one character of a number', () {
      expect(keys('1 2 3 ⌫'), ['12']);
      expect(keys('1 ⌫'), <String>[]);
      expect(keys('2 + ⌫'), ['2']);
      expect(keys('sin( ⌫'), <String>[]);
      expect(E.backspace(const []), <String>[]);
    });
    test('C clears the number being typed, else everything', () {
      expect(keys('2 + 3 4 C'), ['2', '+']);
      expect(keys('2 + C'), <String>[]);
    });
  });

  group('implicit multiplication input', () {
    test('digit after closing paren or constant', () {
      expect(keys('( 2 ) 3'), ['(', '2', ')', '3']);
      expect(keys('π 2'), ['π', '2']);
    });
    test('function after number', () {
      expect(keys('2 sin('), ['2', 'sin(']);
    });
  });

  group('limits', () {
    test('token count is capped', () {
      var t = <String>[];
      for (var i = 0; i < 200; i++) {
        t = E.binary(E.digit(t, 1), Tok.plus);
      }
      expect(t.length, lessThanOrEqualTo(E.maxTokens));
      expect(E.decimalPoint(E.operandStart(t, Tok.pi)).length, E.maxTokens);
      expect(E.toggleSign(t).length, E.maxTokens);
    });
  });

  test('isSingleNumber', () {
    expect(E.isSingleNumber(['5']), isTrue);
    expect(E.isSingleNumber([valueToken(Value.one)]), isTrue);
    expect(E.isSingleNumber(['5', '+']), isFalse);
    expect(E.isSingleNumber(['π']), isFalse);
    expect(E.isSingleNumber(['(', '−', '5', ')']), isTrue);
    expect(E.isSingleNumber(['1', '(', '−', '5', ')']), isFalse);
  });
}
