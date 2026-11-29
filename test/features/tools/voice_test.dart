import 'dart:io';

import 'package:calculator/features/calculator/domain/expression/evaluator.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:calculator/features/calculator/domain/number_format.dart';
import 'package:calculator/features/tools/domain/voice.dart';
import 'package:flutter_test/flutter_test.dart';

VoiceGrammar load(String id, {VoiceGrammar? base}) => VoiceGrammar.parse(
  File('assets/voice/grammars/$id.json').readAsStringSync(),
  base: base,
);

final VoiceGrammar en = load('en');
final VoiceGrammar hi = load('hi');
final VoiceGrammar hinglish = load('hinglish', base: en);

const _fmt = NumberFormatter(NumberFormatStyle.international);

/// What was understood: a calculator result, or `value category:from→to`.
String? hear(String speech, VoiceGrammar g) =>
    switch (VoiceParser.parse(speech, g)) {
      VoiceExpression(:final tokens) => _fmt.plain(
        const Evaluator().evaluateTokens(tokens),
      ),
      VoiceConversion(:final value, :final category, :final from, :final to) =>
        '${_fmt.plain(Value(value))} $category:$from→$to',
      null => null,
    };

void main() {
  group('English', () {
    final cases = {
      'twelve times five': '60',
      '12 into 5': '60',
      'two hundred and fifty plus forty five': '295',
      'what is 100 divided by 8': '12.5',
      'three point one four times two': '6.28',
      'one lakh fifty thousand minus 1': '149999',
      'two crore': '20000000',
      'ten million': '10000000',
      'five squared': '25',
      'two to the power of ten': '1024',
      'square root of 144': '12',
      '20 percent of 500': '100',
      '15% of 200': '30',
      'minus five plus three': '-2',
      '7 x 6': '42',
      '1,000 + 2,500': '3500',
      'half of 50': null, // "of" alone isn't an operator
      'a quarter plus a half': '0.75',
      'five factorial': '120',
      'open bracket two plus three close bracket times four': '20',
      '9 - 4 = ?': '5',
    };
    for (final MapEntry(key: speech, value: expected) in cases.entries) {
      test('"$speech" → $expected', () => expect(hear(speech, en), expected));
    }
  });

  group('English conversions', () {
    final cases = {
      'convert 5 kilometres to miles': '5 length:km→mi',
      '100 dollars in rupees': '100 currency:USD→INR',
      'how many litres in 2 gallons': '2 volume:galUS→L',
      '2 gallons in litres': '2 volume:galUS→L',
      'minus 40 degrees celsius to fahrenheit': '-40 temperature:C→F',
      '60 miles per hour in km per hour': '60 speed:mph→kmh',
      '5 kg to grams': '5 weight:kg→g',
      '5 kg to miles': null, // different categories
    };
    for (final MapEntry(key: speech, value: expected) in cases.entries) {
      test('"$speech" → $expected', () => expect(hear(speech, en), expected));
    }
  });

  group('Hindi', () {
    final cases = {
      'ढाई सौ लीटर को गैलन में': '250 volume:L→galUS', // ARCHITECTURE §12
      'दो सौ पचास जोड़ चालीस': '290',
      'साढ़े तीन सौ गुणा दो': '700',
      'सवा सौ': '125',
      'सवा दो': '2.25',
      'पौने दो सौ': '175',
      'डेढ़ हज़ार': '1500',
      'डेढ़ हजार': '1500', // with or without nukta
      'एक लाख पचास हजार': '150000',
      'पाँच करोड़': '50000000',
      'पांच करोड़': '50000000',
      '500 का 20 प्रतिशत': '100',
      'पांच सौ का बीस प्रतिशत कितना होता है': '100',
      'सौ भाग चार': '25',
      'नौ का वर्ग': '81',
      'निन्यानवे माइनस एक': '98',
      '100 डॉलर को रुपये में': '100 currency:USD→INR',
      'दस किलोमीटर को मील में': '10 length:km→mi',
      'तीन दशमलव पांच गुणा दो': '7',
      'सवा': null, // a fraction word on its own
    };
    for (final MapEntry(key: speech, value: expected) in cases.entries) {
      test('"$speech" → $expected', () => expect(hear(speech, hi), expected));
    }

    test('all 100 number words map to 0–99', () {
      for (var n = 0; n < 100; n++) {
        expect(hi.numbers.values, contains('$n'), reason: '$n');
      }
    });
  });

  group('Hinglish', () {
    final cases = {
      'dhai sau litre ko gallon mein': '250 volume:L→galUS',
      'do sau guna teen': '600',
      'saadhe teen sau': '350',
      'sava sau plus pachaas': '175',
      'paune do': '1.75',
      'dedh lakh': '150000',
      'pachaas hazaar bhaag do': '25000',
      '500 ka 20 pratishat kitna hota hai': '100',
      'twenty five times four': '100', // English words still work
      'char ka square': '16',
    };
    for (final MapEntry(key: speech, value: expected) in cases.entries) {
      test('"$speech" → $expected', () {
        expect(hear(speech, hinglish), expected);
      });
    }
  });

  group('rejects what it does not understand', () {
    for (final s in [
      '',
      'hello there',
      'plus plus',
      'two three',
      'point',
      'five to',
      'litres',
    ]) {
      test('"$s"', () => expect(VoiceParser.parse(s, en), isNull));
    }
  });

  group('grammar loading', () {
    test('metadata and inheritance', () {
      expect(en.locale, 'en-IN');
      expect(hi.locale, 'hi-IN');
      expect(hinglish.name, 'Hinglish');
      expect(hinglish.numbers['twenty'], '20', reason: 'inherited');
      expect(hinglish.numbers['do'], '2', reason: 'own');
      expect(hinglish.fillers, contains('what is'));
    });

    test('normalisation', () {
      expect(VoiceGrammar.normalize('  हज़ार  '), 'हजार');
      expect(VoiceGrammar.normalize('पाँच'), 'पांच');
      expect(VoiceGrammar.normalize('Five  Hundred'), 'five hundred');
    });

    test('bad grammar files are rejected', () {
      expect(() => VoiceGrammar.parse('[]'), throwsFormatException);
      expect(() => VoiceGrammar.parse('{}'), throwsFormatException);
      final minimal = VoiceGrammar.parse('{"id": "x"}');
      expect(minimal.name, 'x');
      expect(minimal.locale, 'en-IN');
      expect(minimal.numbers, isEmpty);
    });
  });
}
