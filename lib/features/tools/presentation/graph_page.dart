import 'dart:math' as math;

import 'package:calculator/features/calculator/domain/expression/ast.dart';
import 'package:calculator/features/calculator/domain/math/calc_math.dart';
import 'package:calculator/features/tools/domain/plot.dart';
import 'package:calculator/features/tools/presentation/tool_widgets.dart';
import 'package:calculator/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const graphFunctionCount = 3;
const _defaults = ['sin(x)', 'x^2/8 − 2', ''];

/// Plots up to three functions of x: pinch to zoom, drag to pan, touch and
/// hold (then slide) to trace.
class GraphPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<GraphPage> createState() => _GraphPageState();
}

class _GraphPageState extends ConsumerState<GraphPage> {
  GraphView? _view;
  double? _traceX;

  // Gesture bookkeeping.
  late GraphView _startView;
  late Offset _startFocal;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = [
      theme.colorScheme.primary,
      theme.colorScheme.tertiary,
      theme.colorScheme.error,
    ];
    final unit = inputOf(ref, 'graph.unit', 'rad') == 'deg'
        ? AngleUnit.degrees
        : AngleUnit.radians;
    final texts = [
      for (var i = 0; i < graphFunctionCount; i++)
        inputOf(ref, 'graph.f${i + 1}', _defaults[i]),
    ];
    // Positions matter (colours, labels), so empty slots stay null.
    final nodes = texts
        .map((t) => t.trim().isEmpty ? null : parseFunction(t))
        .toList();

    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < graphFunctionCount; i++)
          _FunctionField(
            index: i,
            color: colors[i],
            fallback: _defaults[i],
            invalid: texts[i].trim().isNotEmpty && nodes[i] == null,
          ),
      ],
    );

    final plot = LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final view =
            _view ?? GraphView.standard(size.height / math.max(size.width, 1));
        double toX(double px) => view.minX + px / size.width * view.width;
        double toY(double py) => view.maxY - py / size.height * view.height;

        return GestureDetector(
          key: const Key('graph_canvas'),
          onScaleStart: (d) {
            _startView = view;
            _startFocal = d.localFocalPoint;
          },
          onScaleUpdate: (d) {
            final start = _startView;
            final dx =
                (d.localFocalPoint.dx - _startFocal.dx) /
                size.width *
                start.width;
            final dy =
                (d.localFocalPoint.dy - _startFocal.dy) /
                size.height *
                start.height;
            var next = start.panBy(-dx, dy);
            if (d.scale != 1) {
              final cx =
                  next.minX + d.localFocalPoint.dx / size.width * next.width;
              final cy =
                  next.maxY - d.localFocalPoint.dy / size.height * next.height;
              next = next.zoom(d.scale, cx, cy);
            }
            setState(() {
              _view = next;
              _traceX = null;
            });
          },
          onLongPressStart: (d) =>
              setState(() => _traceX = toX(d.localPosition.dx)),
          onLongPressMoveUpdate: (d) =>
              setState(() => _traceX = toX(d.localPosition.dx)),
          child: ClipRect(
            child: CustomPaint(
              size: size,
              painter: GraphPainter(
                view: view,
                functions: nodes,
                colors: colors,
                unit: unit,
                traceX: _traceX,
                gridColor: theme.colorScheme.outlineVariant,
                axisColor: theme.colorScheme.onSurfaceVariant,
                labelStyle: theme.textTheme.labelSmall!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                background: theme.colorScheme.surfaceContainerLowest,
              ),
              child: _traceX == null
                  ? null
                  : _TraceLabel(
                      x: _traceX!,
                      values: nodes
                          .map(
                            (n) => n == null ? null : plotAt(n, _traceX!, unit),
                          )
                          .toList(),
                      colors: colors,
                      toY: toY,
                    ),
            ),
          ),
        );
      },
    );

    final landscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.toolGraph),
        actions: [
          TextButton(
            key: const Key('graph_unit'),
            onPressed: () => ref
                .read(toolInputsProvider.notifier)
                .set('graph.unit', unit == AngleUnit.degrees ? 'rad' : 'deg'),
            child: Text(unit == AngleUnit.degrees ? 'DEG' : 'RAD'),
          ),
          IconButton(
            key: const Key('graph_reset'),
            tooltip: l.resetView,
            icon: const Icon(Icons.center_focus_strong_outlined),
            onPressed: () => setState(() {
              _view = null;
              _traceX = null;
            }),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: landscape
            ? Row(
                children: [
                  SizedBox(
                    width: 280,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(8),
                      child: fields,
                    ),
                  ),
                  Expanded(child: plot),
                ],
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                    child: fields,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(l.traceHint, style: theme.textTheme.bodySmall),
                  ),
                  Expanded(child: plot),
                ],
              ),
      ),
    );
  }
}

class _FunctionField extends StatelessWidget {
  const new({
    required this.index,
    required this.color,
    required this.fallback,
    required this.invalid,
  });

  final int index;
  final Color color;
  final String fallback;
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 22, right: 8),
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        Expanded(
          child: _GraphTextField(
            inputKey: 'graph.f${index + 1}',
            fallback: fallback,
            label: l.functionLabel(index + 1),
            hint: l.graphHint,
            error: invalid ? l.errorSyntax : null,
          ),
        ),
      ],
    );
  }
}

/// Text field for an expression (letters allowed), bound to tool inputs.
class _GraphTextField extends ConsumerStatefulWidget {
  const new({
    required this.inputKey,
    required this.fallback,
    required this.label,
    required this.hint,
    this.error,
  });

  final String inputKey;
  final String fallback;
  final String label;
  final String hint;
  final String? error;

  @override
  ConsumerState<_GraphTextField> createState() => _GraphTextFieldState();
}

class _GraphTextFieldState extends ConsumerState<_GraphTextField> {
  late final TextEditingController _c = TextEditingController(
    text: ref.read(toolInputsProvider)[widget.inputKey] ?? widget.fallback,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: TextField(
      key: Key('field_${widget.inputKey}'),
      controller: _c,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.visiblePassword, // no autocorrect UI
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        errorText: widget.error,
        isDense: true,
        border: const OutlineInputBorder(),
        prefixText: 'y = ',
      ),
      onChanged: (v) =>
          ref.read(toolInputsProvider.notifier).set(widget.inputKey, v),
    ),
  );
}

class _TraceLabel extends StatelessWidget {
  const new({
    required this.x,
    required this.values,
    required this.colors,
    required this.toY,
  });

  final double x;
  final List<double?> values;
  final List<Color> colors;
  final double Function(double) toY;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: Card(
        key: const Key('trace_label'),
        margin: const EdgeInsets.all(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('x = ${formatAxis(x)}', style: theme.textTheme.bodySmall),
              for (var i = 0; i < values.length; i++)
                if (values[i] != null)
                  Text(
                    'y${i + 1} = '
                    '${values[i]!.isFinite ? formatAxis(values[i]!) : '—'}',
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: colors[i],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Short number text for axes and trace (6 significant digits).
String formatAxis(double v) {
  if (v == 0) return '0';
  final a = v.abs();
  if (a >= 1e6 || a < 1e-4) {
    return v
        .toStringAsExponential(3)
        .replaceFirst('e+', 'E')
        .replaceFirst('e', 'E');
  }
  var s = v.toStringAsPrecision(6);
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  return s.replaceFirst('-', '−');
}

class GraphPainter extends CustomPainter {
  new({
    required this.view,
    required this.functions,
    required this.colors,
    required this.unit,
    required this.traceX,
    required this.gridColor,
    required this.axisColor,
    required this.labelStyle,
    required this.background,
  });

  final GraphView view;
  final List<Node?> functions;
  final List<Color> colors;
  final AngleUnit unit;
  final double? traceX;
  final Color gridColor;
  final Color axisColor;
  final TextStyle labelStyle;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    double px(double x) => (x - view.minX) / view.width * size.width;
    double py(double y) => (view.maxY - y) / view.height * size.height;

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final axis = Paint()
      ..color = axisColor
      ..strokeWidth = 1.5;
    final step = GraphView.niceStep(math.min(view.width, view.height));

    void label(String text, Offset at) {
      TextPainter(
          text: TextSpan(text: text, style: labelStyle),
          textDirection: TextDirection.ltr,
        )
        ..layout()
        ..paint(canvas, at);
    }

    final axisY = py(0).clamp(0.0, size.height - 14);
    final axisX = px(0).clamp(0.0, size.width - 30);

    for (var x = (view.minX / step).ceil() * step; x <= view.maxX; x += step) {
      final p = px(x);
      canvas.drawLine(Offset(p, 0), Offset(p, size.height), grid);
      if (x.abs() > step / 2) label(formatAxis(x), Offset(p + 2, axisY));
    }
    for (var y = (view.minY / step).ceil() * step; y <= view.maxY; y += step) {
      final p = py(y);
      canvas.drawLine(Offset(0, p), Offset(size.width, p), grid);
      if (y.abs() > step / 2) label(formatAxis(y), Offset(axisX + 2, p));
    }
    canvas
      ..drawLine(Offset(0, py(0)), Offset(size.width, py(0)), axis)
      ..drawLine(Offset(px(0), 0), Offset(px(0), size.height), axis);

    for (var i = 0; i < functions.length; i++) {
      final f = functions[i];
      if (f == null) continue;
      final paint = Paint()
        ..color = colors[i]
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      final path = Path();
      var drawing = false;
      double? lastY;
      final samples = size.width.ceil() * 2;
      for (var s = 0; s <= samples; s++) {
        final sx = s / samples * size.width;
        final y = plotAt(f, view.minX + sx / size.width * view.width, unit);
        if (!y.isFinite) {
          drawing = false;
          lastY = null;
          continue;
        }
        final sy = py(y);
        // A huge jump across the view is an asymptote (e.g. tan): break.
        final jump = lastY != null && (sy - lastY).abs() > size.height * 2;
        if (!drawing || jump) {
          path.moveTo(sx, sy.clamp(-1e5, 1e5));
          drawing = true;
        } else {
          path.lineTo(sx, sy.clamp(-1e5, 1e5));
        }
        lastY = sy;
      }
      canvas.drawPath(path, paint);
    }

    final t = traceX;
    if (t != null) {
      final x = px(t);
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = axisColor
          ..strokeWidth = 1,
      );
      for (var i = 0; i < functions.length; i++) {
        final f = functions[i];
        if (f == null) continue;
        final y = plotAt(f, t, unit);
        if (y.isFinite) {
          canvas.drawCircle(Offset(x, py(y)), 5, Paint()..color = colors[i]);
        }
      }
    }
  }

  @override
  bool shouldRepaint(GraphPainter old) =>
      old.view != view ||
      old.functions != functions ||
      old.unit != unit ||
      old.traceX != traceX ||
      old.background != background;
}
