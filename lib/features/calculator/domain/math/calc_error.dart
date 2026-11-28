/// Why an expression could not be evaluated.
enum CalcErrorKind {
  /// Malformed or incomplete expression.
  syntax,

  /// Division (or a negative power) of zero.
  divisionByZero,

  /// Input outside a function's domain, e.g. `ln(−1)` or `tan(90°)`.
  domain,

  /// Result too large to represent (10,000 or more digits).
  overflow,
}

class CalcException implements Exception {
  const new(this.kind);

  final CalcErrorKind kind;

  @override
  String toString() => 'CalcException($kind)';
}
