import 'package:flutter/material.dart';

import '../../../app/theme.dart';

/// A very basic drawing sheet (owner request: puzzles like the water jugs are hard to do
/// in your head). Finger drawing + Clear. Nothing is saved or sent anywhere; the mic
/// keeps listening, so you can talk while you draw.
Future<void> showScratchpad(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      enableDrag: false, // dragging on the sheet draws instead of closing it
      builder: (_) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: const Scratchpad(),
      ),
    );

class Scratchpad extends StatefulWidget {
  const Scratchpad({super.key});
  @override
  State<Scratchpad> createState() => _ScratchpadState();
}

class _ScratchpadState extends State<Scratchpad> {
  final _strokes = <List<Offset>>[];

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(children: [
          Row(children: [
            Text('Scratchpad', style: context.tt.titleMedium),
            const Spacer(),
            TextButton.icon(
              onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
              icon: const Icon(Icons.undo_rounded, size: 18),
              label: const Text('Undo'),
            ),
            TextButton.icon(
              onPressed: _strokes.isEmpty ? null : () => setState(_strokes.clear),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Clear'),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ]),
          Text('Draw with your finger while you explain. Nothing is saved.',
              style: context.tt.bodySmall),
          const SizedBox(height: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: context.sr.surface2,
                child: GestureDetector(
                  onPanStart: (d) => setState(() => _strokes.add([d.localPosition])),
                  onPanUpdate: (d) => setState(() => _strokes.last.add(d.localPosition)),
                  child: CustomPaint(
                    painter: _InkPainter(_strokes, context.cs.primary),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ),
        ]),
      );
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.strokes, this.color);
  final List<List<Offset>> strokes;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.length == 1) {
        canvas.drawCircle(s.first, 2, paint..style = PaintingStyle.fill);
        paint.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_InkPainter old) => true;
}
