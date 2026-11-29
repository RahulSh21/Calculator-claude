import 'package:meta/meta.dart';

enum Radix {
  hex(16),
  dec(10),
  oct(8),
  bin(2);

  new(this.base);

  final int base;

  static const _digits = '0123456789ABCDEF';

  bool allows(String digit) {
    final i = _digits.indexOf(digit.toUpperCase());
    return i >= 0 && i < base;
  }
}

enum WordSize {
  byte(8),
  word(16),
  dword(32),
  qword(64);

  new(this.bits);

  final int bits;
}

enum ProgOp { add, subtract, multiply, divide, mod, and, or, xor, shl, shr }

/// Integer maths in a fixed word size with two's-complement wrap-around,
/// as in a CPU register.
@immutable
class Word {
  const new(this.bits, {required this.signed});

  final int bits;
  final bool signed;

  BigInt get _modulus => BigInt.one << bits;
  BigInt get mask => _modulus - BigInt.one;

  /// The bit pattern of [v], as an unsigned number in [0, 2^bits).
  BigInt pattern(BigInt v) => v & mask;

  /// [v] wrapped to this word and read as signed / unsigned.
  BigInt wrap(BigInt v) {
    final p = pattern(v);
    if (signed && p >= (_modulus >> 1)) return p - _modulus;
    return p;
  }

  BigInt get min => signed ? -(_modulus >> 1) : BigInt.zero;
  BigInt get max => signed ? (_modulus >> 1) - BigInt.one : mask;

  /// Applies [op]. Returns null for division / modulo by zero.
  BigInt? apply(BigInt a, ProgOp op, BigInt b) {
    final ua = pattern(a);
    final shift = pattern(b).toInt().clamp(0, bits);
    final BigInt r;
    switch (op) {
      case ProgOp.add:
        r = a + b;
      case ProgOp.subtract:
        r = a - b;
      case ProgOp.multiply:
        r = a * b;
      case ProgOp.divide:
        if (b == BigInt.zero) return null;
        r = a ~/ b; // truncates toward zero, like C
      case ProgOp.mod:
        if (b == BigInt.zero) return null;
        r = a.remainder(b);
      case ProgOp.and:
        r = ua & pattern(b);
      case ProgOp.or:
        r = ua | pattern(b);
      case ProgOp.xor:
        r = ua ^ pattern(b);
      case ProgOp.shl:
        r = ua << shift;
      case ProgOp.shr:
        // Arithmetic shift for signed words, logical for unsigned.
        r = signed ? wrap(a) >> shift : ua >> shift;
    }
    return wrap(r);
  }

  BigInt not(BigInt a) => wrap(~pattern(a) & mask);

  BigInt negate(BigInt a) => wrap(-a);

  /// Text of [v] in [radix]: DEC shows the signed / unsigned value, the
  /// others show the bit pattern (two's complement for negatives).
  String format(BigInt v, Radix radix) {
    final w = wrap(v);
    if (radix == Radix.dec) return w.toString();
    return pattern(w).toRadixString(radix.base).toUpperCase();
  }

  /// Parses [text] typed in [radix]; null if invalid or out of range.
  /// A leading `-` is allowed in decimal only.
  BigInt? parse(String text, Radix radix) {
    final negative = radix == Radix.dec && text.startsWith('-');
    final digits = negative ? text.substring(1) : text;
    if (digits.isEmpty || !digits.split('').every(radix.allows)) return null;
    final v = BigInt.parse(digits, radix: radix.base);
    if (radix == Radix.dec) {
      final signedV = negative ? -v : v;
      return signedV > max || signedV < min ? null : signedV;
    }
    return v > mask ? null : wrap(v);
  }
}

/// Groups binary in nibbles (`1010 0101`) and hex in pairs for reading.
String groupDigits(String digits, Radix radix) {
  final size = switch (radix) {
    Radix.bin => 4,
    Radix.hex => 2,
    Radix.oct => 3,
    Radix.dec => 3,
  };
  final negative = digits.startsWith('-');
  final d = negative ? digits.substring(1) : digits;
  final groups = <String>[];
  for (var end = d.length; end > 0; end -= size) {
    groups.insert(0, d.substring(end - size < 0 ? 0 : end - size, end));
  }
  final sep = radix == Radix.dec ? ',' : ' ';
  return '${negative ? '−' : ''}${groups.join(sep)}';
}

/// State of the programmer keypad: `acc op entry`, evaluated left to right
/// (like a desk calculator). Pure: every method returns a new state.
@immutable
class ProgrammerState {
  new({
    this.radix = Radix.dec,
    this.size = WordSize.dword,
    this.signed = true,
    BigInt? acc,
    this.op,
    this.entry = '',
    this.error = false,
  }) : acc = acc ?? BigInt.zero;

  final Radix radix;
  final WordSize size;
  final bool signed;

  /// Accumulated value (left operand / last result).
  final BigInt acc;

  /// Pending binary operation.
  final ProgOp? op;

  /// Digits being typed in [radix] (empty when none).
  final String entry;

  /// Last operation divided by zero.
  final bool error;

  Word get word => Word(size.bits, signed: signed);

  /// The number on screen: what's being typed, else the accumulator.
  BigInt get value =>
      entry.isEmpty ? acc : (word.parse(entry, radix) ?? BigInt.zero);

  ProgrammerState _copy({
    Radix? radix,
    WordSize? size,
    bool? signed,
    BigInt? acc,
    ProgOp? Function()? op,
    String? entry,
    bool? error,
  }) => ProgrammerState(
    radix: radix ?? this.radix,
    size: size ?? this.size,
    signed: signed ?? this.signed,
    acc: acc ?? this.acc,
    op: op != null ? op() : this.op,
    entry: entry ?? this.entry,
    error: error ?? this.error,
  );

  ProgrammerState digit(String d) {
    final digitUpper = d.toUpperCase();
    if (!radix.allows(digitUpper)) return this;
    final base = entry == '0' ? '' : (entry == '-0' ? '-' : entry);
    final next = base + digitUpper;
    if (word.parse(next, radix) == null) return this; // would overflow
    return _copy(entry: next, error: false);
  }

  ProgrammerState backspace() =>
      entry.isEmpty ? this : _copy(entry: entry.substring(0, entry.length - 1));

  ProgrammerState clear() =>
      ProgrammerState(radix: radix, size: size, signed: signed);

  ProgrammerState operator_(ProgOp next) {
    final s = _settle();
    if (s.error) return s;
    return s._copy(op: () => next);
  }

  ProgrammerState equals() => _settle()._copy(op: () => null);

  /// Folds `acc op entry` into acc.
  ProgrammerState _settle() {
    if (entry.isEmpty) return _copy(error: false);
    final v = value;
    final pending = op;
    if (pending == null) return _copy(acc: v, entry: '', error: false);
    final r = word.apply(acc, pending, v);
    if (r == null) {
      return _copy(acc: BigInt.zero, op: () => null, entry: '', error: true);
    }
    return _copy(acc: r, entry: '', error: false);
  }

  ProgrammerState not() => _unary(word.not);
  ProgrammerState negate() => _unary(word.negate);

  ProgrammerState _unary(BigInt Function(BigInt) f) {
    final r = f(value);
    return entry.isEmpty
        ? _copy(acc: r, error: false)
        : _copy(entry: word.format(r, radix));
  }

  /// Switches the input base, keeping the value.
  ProgrammerState withRadix(Radix r) {
    if (r == radix) return this;
    if (entry.isEmpty) return _copy(radix: r);
    return _copy(radix: r, entry: word.format(value, r));
  }

  /// Changes the word size / signedness, truncating values to fit.
  ProgrammerState withWord({WordSize? size, bool? signed}) {
    final v = value;
    final next = ProgrammerState(
      radix: radix,
      size: size ?? this.size,
      signed: signed ?? this.signed,
      op: op,
      acc: Word(
        (size ?? this.size).bits,
        signed: signed ?? this.signed,
      ).wrap(acc),
    );
    if (entry.isEmpty) return next;
    return next._copy(entry: next.word.format(v, radix));
  }
}
