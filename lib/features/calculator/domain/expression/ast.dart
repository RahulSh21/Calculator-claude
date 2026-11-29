import 'package:calculator/features/calculator/domain/math/value.dart';

/// Expression tree produced by the parser.
sealed class Node {
  const new();
}

final class ValueNode extends Node {
  const new(this.value);
  final Value value;
}

enum Constant { pi, e }

/// The graph variable `x`.
final class VariableNode extends Node {
  const new();
}

final class ConstantNode extends Node {
  const new(this.constant);
  final Constant constant;
}

final class NegateNode extends Node {
  const new(this.operand);
  final Node operand;
}

enum BinaryOp { add, subtract, multiply, divide, power, root }

final class BinaryNode extends Node {
  const new(this.op, this.left, this.right);
  final BinaryOp op;
  final Node left;
  final Node right;
}

enum PostfixOp { percent, factorial, square, cube, reciprocal }

final class PostfixNode extends Node {
  const new(this.op, this.operand);
  final PostfixOp op;
  final Node operand;
}

/// `base + pct%` / `base − pct%`: percentage of the left operand.
final class PercentOfNode extends Node {
  const new(this.base, this.percent, {required this.add});
  final Node base;
  final Node percent;
  final bool add;
}

final class FunctionNode extends Node {
  const new(this.name, this.argument);

  /// Token without the trailing `(`, e.g. `sin`, `asinh`, `pow10`.
  final String name;
  final Node argument;
}
