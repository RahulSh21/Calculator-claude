import 'dart:math' as math;

import 'package:calculator/features/calculator/domain/expression/ast.dart';
import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/expression/tokenizer.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';

/// Parses a graph function like `x^2 − 3x + 1` or `sin(x)/x`.
/// Returns null when the text isn't a valid expression.
Node? parseFunction(String text) {
  final tokens = Tokenizer.tokenize(text, variable: true);
  if (tokens == null) return null;
  try {
    return Parser.parse(tokens);
  } on CalcException {
    return null;
  }
}

/// Fast double-precision evaluation of [node] at [x], for plotting only
/// (the calculator itself uses the exact engine). Undefined points are NaN.
double plotAt(Node node, double x, AngleUnit unit) {
  double toRad(double a) => unit == AngleUnit.degrees ? a * math.pi / 180 : a;
  double fromRad(double a) => unit == AngleUnit.degrees ? a * 180 / math.pi : a;

  double f(Node n) => switch (n) {
    ValueNode(:final value) => value.r.toDouble(),
    VariableNode() => x,
    ConstantNode(constant: Constant.pi) => math.pi,
    ConstantNode(constant: Constant.e) => math.e,
    NegateNode(:final operand) => -f(operand),
    BinaryNode(:final op, :final left, :final right) => _binary(
      op,
      f(left),
      f(right),
    ),
    PostfixNode(:final op, :final operand) => _postfix(op, f(operand)),
    PercentOfNode(:final base, :final percent, :final add) => () {
      final b = f(base);
      final d = b * f(percent) / 100;
      return add ? b + d : b - d;
    }(),
    FunctionNode(:final name, :final argument) => () {
      final a = f(argument);
      return switch (name) {
        'sin' => math.sin(toRad(a)),
        'cos' => math.cos(toRad(a)),
        'tan' => math.tan(toRad(a)),
        'asin' => fromRad(math.asin(a)),
        'acos' => fromRad(math.acos(a)),
        'atan' => fromRad(math.atan(a)),
        'sinh' => (math.exp(a) - math.exp(-a)) / 2,
        'cosh' => (math.exp(a) + math.exp(-a)) / 2,
        'tanh' => _tanh(a),
        'asinh' => math.log(a + math.sqrt(a * a + 1)),
        'acosh' => a < 1 ? double.nan : math.log(a + math.sqrt(a * a - 1)),
        'atanh' =>
          a.abs() >= 1 ? double.nan : 0.5 * math.log((1 + a) / (1 - a)),
        'ln' => a <= 0 ? double.nan : math.log(a),
        'log' => a <= 0 ? double.nan : math.log(a) / math.ln10,
        'sqrt' => a < 0 ? double.nan : math.sqrt(a),
        'cbrt' =>
          a < 0
              ? -math.pow(-a, 1 / 3).toDouble()
              : math.pow(a, 1 / 3).toDouble(),
        'abs' => a.abs(),
        'exp' => math.exp(a),
        'pow10' => math.pow(10, a).toDouble(),
        _ => double.nan,
      };
    }(),
  };

  return f(node);
}

double _tanh(double a) {
  if (a > 20) return 1;
  if (a < -20) return -1;
  final e2 = math.exp(2 * a);
  return (e2 - 1) / (e2 + 1);
}

double _binary(BinaryOp op, double a, double b) => switch (op) {
  BinaryOp.add => a + b,
  BinaryOp.subtract => a - b,
  BinaryOp.multiply => a * b,
  BinaryOp.divide => b == 0 ? double.nan : a / b,
  BinaryOp.power => _pow(a, b),
  BinaryOp.root => a == 0 ? double.nan : _pow(b, 1 / a),
};

/// Real power, including odd roots of negatives (`(−8)^(1/3) = −2`).
double _pow(double a, double b) {
  if (a >= 0 || b == b.roundToDouble()) return math.pow(a, b).toDouble();
  final inv = 1 / b;
  final n = inv.roundToDouble();
  if ((inv - n).abs() < 1e-9 && n.toInt().isOdd) {
    return -math.pow(-a, b).toDouble();
  }
  return double.nan;
}

double _postfix(PostfixOp op, double a) => switch (op) {
  PostfixOp.percent => a / 100,
  PostfixOp.square => a * a,
  PostfixOp.cube => a * a * a,
  PostfixOp.reciprocal => a == 0 ? double.nan : 1 / a,
  PostfixOp.factorial => _factorial(a),
};

double _factorial(double a) {
  if (a < 0 || a != a.roundToDouble() || a > 170) return double.nan;
  var r = 1.0;
  for (var i = 2; i <= a; i++) {
    r *= i;
  }
  return r;
}

/// The visible part of the plane.
class GraphView {
  const new({
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  /// x from −10 to 10, y scaled to keep squares square on a [aspect] screen
  /// (height / width).
  factory standard(double aspect) =>
      GraphView(minX: -10, maxX: 10, minY: -10 * aspect, maxY: 10 * aspect);

  final double minX;
  final double maxX;
  final double minY;
  final double maxY;

  double get width => maxX - minX;
  double get height => maxY - minY;

  /// Moves by a fraction of the view (dx, dy in view units).
  GraphView panBy(double dx, double dy) => GraphView(
    minX: minX + dx,
    maxX: maxX + dx,
    minY: minY + dy,
    maxY: maxY + dy,
  );

  /// Zooms by [factor] (> 1 zooms in) around ([cx], [cy]). Clamped so the
  /// view stays between 1e-6 and 1e6 units wide.
  GraphView zoom(double factor, double cx, double cy) {
    final newWidth = (width / factor).clamp(1e-6, 1e6);
    final k = newWidth / width;
    return GraphView(
      minX: cx - (cx - minX) * k,
      maxX: cx + (maxX - cx) * k,
      minY: cy - (cy - minY) * k,
      maxY: cy + (maxY - cy) * k,
    );
  }

  /// A "nice" grid step (1, 2 or 5 × 10ⁿ) giving about [lines] grid lines.
  static double niceStep(double span, {int lines = 8}) {
    final raw = span / lines;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final n = raw / mag;
    final nice = n < 1.5 ? 1 : (n < 3.5 ? 2 : (n < 7.5 ? 5 : 10));
    return nice * mag;
  }
}
