import 'package:flutter/material.dart';

/// A 3x3 interactive gesture pattern pad that emits a string like "0-1-2-5-8"
/// when the user completes drawing a pattern.
class PatternLockPad extends StatefulWidget {
  final ValueChanged<String> onPatternComplete;
  final bool showError;
  final double size;

  const PatternLockPad({
    super.key,
    required this.onPatternComplete,
    this.showError = false,
    this.size = 250,
  });

  @override
  State<PatternLockPad> createState() => _PatternLockPadState();
}

class _PatternLockPadState extends State<PatternLockPad> {
  final List<int> _selectedDots = [];
  Offset? _currentPointer;

  Offset _dotCenter(int index, double size) {
    final row = index ~/ 3;
    final col = index % 3;
    final cell = size / 3;
    return Offset(col * cell + cell / 2, row * cell + cell / 2);
  }

  void _handlePoint(Offset localPosition) {
    final cell = widget.size / 3;
    final hitRadius = cell * 0.34;

    setState(() {
      _currentPointer = localPosition;
      for (int i = 0; i < 9; i++) {
        final center = _dotCenter(i, widget.size);
        if ((localPosition - center).distance <= hitRadius &&
            !_selectedDots.contains(i)) {
          _selectedDots.add(i);
        }
      }
    });
  }

  void _finishGesture() {
    if (_selectedDots.isEmpty) return;
    final pattern = _selectedDots.join('-');
    setState(() {
      _currentPointer = null;
      _selectedDots.clear();
    });
    widget.onPatternComplete(pattern);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = widget.showError
        ? Colors.redAccent
        : const Color(0xFF1A73E8);
    final inactiveColor = isDark ? Colors.white30 : Colors.grey.shade400;

    return GestureDetector(
      onPanStart: (details) => _handlePoint(details.localPosition),
      onPanUpdate: (details) => _handlePoint(details.localPosition),
      onPanEnd: (_) => _finishGesture(),
      onPanCancel: _finishGesture,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _PatternPainter(
            selectedDots: List.unmodifiable(_selectedDots),
            currentPointer: _currentPointer,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
            size: widget.size,
          ),
        ),
      ),
    );
  }
}

class _PatternPainter extends CustomPainter {
  final List<int> selectedDots;
  final Offset? currentPointer;
  final Color activeColor;
  final Color inactiveColor;
  final double size;

  _PatternPainter({
    required this.selectedDots,
    required this.currentPointer,
    required this.activeColor,
    required this.inactiveColor,
    required this.size,
  });

  Offset _dotCenter(int index) {
    final row = index ~/ 3;
    final col = index % 3;
    final cell = size / 3;
    return Offset(col * cell + cell / 2, row * cell + cell / 2);
  }

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final linePaint = Paint()
      ..color = activeColor.withValues(alpha: 0.75)
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (selectedDots.length > 1) {
      final path = Path();
      final first = _dotCenter(selectedDots.first);
      path.moveTo(first.dx, first.dy);
      for (int i = 1; i < selectedDots.length; i++) {
        final next = _dotCenter(selectedDots[i]);
        path.lineTo(next.dx, next.dy);
      }
      if (currentPointer != null) {
        path.lineTo(currentPointer!.dx, currentPointer!.dy);
      }
      canvas.drawPath(path, linePaint);
    } else if (selectedDots.length == 1 && currentPointer != null) {
      final first = _dotCenter(selectedDots.first);
      canvas.drawLine(first, currentPointer!, linePaint);
    }

    for (int i = 0; i < 9; i++) {
      final center = _dotCenter(i);
      final isSelected = selectedDots.contains(i);

      if (isSelected) {
        final ringPaint = Paint()
          ..color = activeColor.withValues(alpha: 0.2)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(center, 22, ringPaint);
      }

      final dotPaint = Paint()
        ..color = isSelected ? activeColor : inactiveColor
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, isSelected ? 10 : 7, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter oldDelegate) {
    return oldDelegate.selectedDots != selectedDots ||
        oldDelegate.currentPointer != currentPointer ||
        oldDelegate.activeColor != activeColor;
  }
}
