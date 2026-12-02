import 'package:calculator/features/calculator/domain/expression/ast.dart';
import 'package:calculator/features/calculator/domain/expression/tokens.dart';
import 'package:calculator/features/calculator/domain/math/calc_error.dart';
import 'package:calculator/features/calculator/domain/math/value.dart';
import 'package:rational/rational.dart';

/// Pratt parser over editor tokens. No `eval`, no string execution.
///
/// Binding powers (higher binds tighter):
/// `+ −` 10 · `× ÷` and implicit multiplication 20 · unary `−` 30 ·
/// `^ ʸ√` 40 (right-associative) · postfix `% ! ² ³ ⁻¹` 50.
class Parser {
  new(this._tokens);

  /// Parses [tokens] into a tree, throwing [CalcException] (syntax) when the
  /// expression is malformed or incomplete.
  static Node parse(List<String> tokens) => Parser(tokens)._parseAll();

  final List<String> _tokens;
  int _pos = 0;

  static const _unaryBp = 30;
  static const _postfixBp = 50;

  Node _parseAll() {
    if (_tokens.isEmpty) throw _syntax;
    final node = _expression(0);
    if (_pos != _tokens.length) throw _syntax;
    return node;
  }

  static const _syntax = CalcException(CalcErrorKind.syntax);

  String? get _peek => _pos < _tokens.length ? _tokens[_pos] : null;

  String _next() {
    if (_pos >= _tokens.length) throw _syntax;
    return _tokens[_pos++];
  }

  Node _expression(int minBp) {
    var left = _prefix();
    while (true) {
      final t = _peek;
      if (t == null) break;

      final postfix = _postfixOps[t];
      if (postfix != null) {
        if (_postfixBp < minBp) break;
        _pos++;
        left = PostfixNode(postfix, left);
        continue;
      }

      final infix = _infix(t);
      if (infix == null) break;
      final (op, lbp, rbp, implicit) = infix;
      if (lbp < minBp) break;
      if (!implicit) _pos++;
      final right = _expression(rbp);
      if ((op == BinaryOp.add || op == BinaryOp.subtract) &&
          right is PostfixNode &&
          right.op == PostfixOp.percent) {
        left = PercentOfNode(left, right.operand, add: op == BinaryOp.add);
      } else {
        left = BinaryNode(op, left, right);
      }
    }
    return left;
  }

  (BinaryOp, int, int, bool)? _infix(String t) => switch (t) {
    Tok.plus => (BinaryOp.add, 10, 11, false),
    Tok.minus => (BinaryOp.subtract, 10, 11, false),
    Tok.times => (BinaryOp.multiply, 20, 21, false),
    Tok.divide => (BinaryOp.divide, 20, 21, false),
    Tok.power => (BinaryOp.power, 40, 39, false),
    Tok.root => (BinaryOp.root, 40, 39, false),
    _ when Tok.startsOperand(t) => (BinaryOp.multiply, 20, 21, true),
    _ => null,
  };

  static const Map<String, PostfixOp> _postfixOps = {
    Tok.percent: PostfixOp.percent,
    Tok.factorial: PostfixOp.factorial,
    Tok.square: PostfixOp.square,
    Tok.cube: PostfixOp.cube,
    Tok.reciprocal: PostfixOp.reciprocal,
  };

  Node _prefix() {
    final t = _next();
    if (t == Tok.minus) return NegateNode(_expression(_unaryBp));
    if (t == Tok.plus) return _expression(_unaryBp);
    if (t == Tok.pi) return const ConstantNode(Constant.pi);
    if (t == Tok.e) return const ConstantNode(Constant.e);
    if (t == Tok.variable) return const VariableNode();
    if (Tok.isValue(t)) return ValueNode(parseValueToken(t));
    if (Tok.isCompleteNumber(t)) return ValueNode(Value(Rational.parse(t)));
    if (t == Tok.open) {
      final inner = _expression(0);
      if (_next() != Tok.close) throw _syntax;
      return inner;
    }
    if (Tok.isFunction(t)) {
      final arg = _expression(0);
      if (_next() != Tok.close) throw _syntax;
      return FunctionNode(t.substring(0, t.length - 1), arg);
    }
    throw _syntax;
  }
}

/// Builds a value token for [v] (Ans, memory recall, history).
String valueToken(Value v) =>
    '${v.exact ? Tok.exactValuePrefix : Tok.approxValuePrefix}${v.toStored()}';

Value parseValueToken(String t) {
  final exact = t.startsWith(Tok.exactValuePrefix);
  final body = t.substring(
    exact ? Tok.exactValuePrefix.length : Tok.approxValuePrefix.length,
  );
  final v = Value.tryParseStored(body, exact: exact);
  if (v == null) throw const CalcException(CalcErrorKind.syntax);
  return v;
}
