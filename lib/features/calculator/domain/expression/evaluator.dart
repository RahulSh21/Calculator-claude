import 'package:calculator/features/calculator/domain/expression/ast.dart';
import 'package:calculator/features/calculator/domain/expression/parser.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';

/// Evaluates expression trees.
class Evaluator {
  const new({this.angleUnit = AngleUnit.degrees, this.x});

  final AngleUnit angleUnit;

  /// Value of the graph variable; expressions using `x` without it are a
  /// syntax error.
  final Value? x;

  /// Parses and evaluates [tokens]. Throws [CalcException].
  Value evaluateTokens(List<String> tokens) => evaluate(Parser.parse(tokens));

  Value evaluate(Node node) => switch (node) {
    ValueNode(:final value) => value,
    ConstantNode(constant: Constant.pi) => CalcMath.pi(),
    ConstantNode(constant: Constant.e) => CalcMath.e(),
    VariableNode() => x ?? (throw const CalcException(CalcErrorKind.syntax)),
    NegateNode(:final operand) => -evaluate(operand),
    BinaryNode(:final op, :final left, :final right) => _binary(
      op,
      evaluate(left),
      evaluate(right),
    ),
    PostfixNode(:final op, :final operand) => _postfix(op, evaluate(operand)),
    PercentOfNode(:final base, :final percent, :final add) => _percentOf(
      evaluate(base),
      evaluate(percent),
      add: add,
    ),
    FunctionNode(:final name, :final argument) => _function(
      name,
      evaluate(argument),
    ),
  };

  Value _binary(BinaryOp op, Value a, Value b) => switch (op) {
    BinaryOp.add => a + b,
    BinaryOp.subtract => a - b,
    BinaryOp.multiply => a * b,
    BinaryOp.divide => a / b,
    BinaryOp.power => CalcMath.power(a, b),
    BinaryOp.root => CalcMath.nthRoot(a, b),
  };

  Value _postfix(PostfixOp op, Value x) => switch (op) {
    PostfixOp.percent => CalcMath.percent(x),
    PostfixOp.factorial => CalcMath.factorial(x),
    PostfixOp.square => CalcMath.square(x),
    PostfixOp.cube => CalcMath.cube(x),
    PostfixOp.reciprocal => CalcMath.reciprocal(x),
  };

  Value _percentOf(Value base, Value pct, {required bool add}) {
    final delta = CalcMath.percentOf(base, pct);
    return add ? base + delta : base - delta;
  }

  Value _function(String name, Value x) => switch (name) {
    'sin' => CalcMath.sin(x, angleUnit),
    'cos' => CalcMath.cos(x, angleUnit),
    'tan' => CalcMath.tan(x, angleUnit),
    'asin' => CalcMath.asin(x, angleUnit),
    'acos' => CalcMath.acos(x, angleUnit),
    'atan' => CalcMath.atan(x, angleUnit),
    'sinh' => CalcMath.sinh(x),
    'cosh' => CalcMath.cosh(x),
    'tanh' => CalcMath.tanh(x),
    'asinh' => CalcMath.asinh(x),
    'acosh' => CalcMath.acosh(x),
    'atanh' => CalcMath.atanh(x),
    'ln' => CalcMath.ln(x),
    'log' => CalcMath.log10(x),
    'sqrt' => CalcMath.sqrt(x),
    'cbrt' => CalcMath.cbrt(x),
    'abs' => CalcMath.abs(x),
    'exp' => CalcMath.exp(x),
    'pow10' => CalcMath.pow10Of(x),
    _ => throw const CalcException(CalcErrorKind.syntax),
  };
}
