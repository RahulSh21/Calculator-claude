/// Editor token vocabulary.
///
/// An expression is a `List<String>` of these tokens. Numbers are single
/// tokens (`"12.5"`, `"3E-4"`); stored values (Ans, MR, history) are
/// `"§numerator/denominator"` or `"≈§numerator/denominator"` for inexact ones.
abstract final class Tok {
  static const plus = '+';
  static const minus = '−';
  static const times = '×';
  static const divide = '÷';
  static const power = '^';
  static const root = 'ʸ√';
  static const percent = '%';
  static const factorial = '!';
  static const square = '²';
  static const cube = '³';
  static const reciprocal = '⁻¹';
  static const open = '(';
  static const close = ')';
  static const pi = 'π';
  static const e = 'e';

  /// The graph variable. Never produced by the calculator keypad.
  static const variable = 'x';

  static const exactValuePrefix = '§';
  static const approxValuePrefix = '≈§';

  /// Binary operators (minus doubles as unary minus).
  static const Set<String> binary = {plus, minus, times, divide, power, root};

  static const Set<String> postfix = {
    percent,
    factorial,
    square,
    cube,
    reciprocal,
  };

  static const Set<String> constants = {pi, e};

  /// Function tokens, all including their opening parenthesis.
  static const functions = {
    'sin(',
    'cos(',
    'tan(',
    'asin(',
    'acos(',
    'atan(',
    'sinh(',
    'cosh(',
    'tanh(',
    'asinh(',
    'acosh(',
    'atanh(',
    'ln(',
    'log(',
    'sqrt(',
    'cbrt(',
    'abs(',
    'exp(',
    'pow10(',
  };

  /// How function tokens are shown on screen.
  static const functionDisplay = {
    'asin(': 'sin⁻¹(',
    'acos(': 'cos⁻¹(',
    'atan(': 'tan⁻¹(',
    'asinh(': 'sinh⁻¹(',
    'acosh(': 'cosh⁻¹(',
    'atanh(': 'tanh⁻¹(',
    'sqrt(': '√(',
    'cbrt(': '∛(',
    'exp(': 'e^(',
    'pow10(': '10^(',
  };

  static final RegExp _number = RegExp(r'^(\d+\.?\d*|\.\d+)(E-?\d+)?$');
  static final RegExp _partialNumber = RegExp(r'^[\d.]+(E-?\d*)?$');

  /// A complete number literal.
  static bool isCompleteNumber(String t) => _number.hasMatch(t);

  /// A number literal, possibly still being typed (`"5."`, `"2E"`, `"2E-"`).
  static bool isNumber(String t) => _partialNumber.hasMatch(t);

  static bool isValue(String t) =>
      t.startsWith(exactValuePrefix) || t.startsWith(approxValuePrefix);

  static bool isFunction(String t) => functions.contains(t);

  /// Tokens that can start an operand.
  static bool startsOperand(String t) =>
      isNumber(t) ||
      isValue(t) ||
      constants.contains(t) ||
      t == variable ||
      t == open ||
      isFunction(t);

  /// Tokens after which an operand is complete.
  static bool endsOperand(String t) =>
      isCompleteNumber(t) ||
      (isNumber(t) && t.endsWith('.')) ||
      isValue(t) ||
      constants.contains(t) ||
      t == variable ||
      t == close ||
      postfix.contains(t);

  static bool opensGroup(String t) => t == open || isFunction(t);
}
