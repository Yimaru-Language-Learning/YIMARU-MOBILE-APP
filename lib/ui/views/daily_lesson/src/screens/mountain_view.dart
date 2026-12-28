import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../content.dart';
import '../models.dart';
import '../progress.dart';
import '../theme.dart';

/// "እንግሊዝኛ ተራራ ለሆነባችሁ": the mountain picture with 30 numbered steps and Yimi on today's step.
/// step = (day - 1) % 30 + 1, mountain = (day + 29) ~/ 30. The help text shows the first time.
class MountainView extends StatefulWidget {
  final Course course;
  final int day; // the last finished day (0 = not started)
  final bool justClimbed; // true right after a lesson
  final VoidCallback onBack;
  final VoidCallback? onRepeat;
  const MountainView({super.key, required this.course, required this.day, required this.justClimbed, required this.onBack, this.onRepeat});

  @override
  State<MountainView> createState() => _MountainViewState();
}

class _MountainViewState extends State<MountainView> {
  List<List<double>>? steps;
  bool showHelp = false;

  @override
  void initState() {
    super.initState();
    Content.mountainSteps().then((s) {
      if (mounted) setState(() => steps = s);
    });
    DailyProgress.load().then((p) {
      if (!mounted) return;
      setState(() => showHelp = !p.seenMountainHelp || widget.day == 0);
      DailyProgress.markMountainHelpSeen();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.course.text;
    final d = widget.day;
    final step = d == 0 ? 0 : (d - 1) % 30 + 1;
    final m = widget.course.mountains[((d.clamp(1, 90) + 29) ~/ 30) - 1];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        child: Row(children: [
          IconButton(onPressed: widget.onBack, icon: const Icon(Icons.chevron_left_rounded, color: Y.mute), tooltip: 'Back'),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.get('mountain_name').am, style: const TextStyle(fontFamily: Y.am, fontSize: 17, fontWeight: FontWeight.w700, color: Y.ink)),
              Text('${m.title} · ${m.titleAm}', style: Y.sub.copyWith(fontSize: 13)),  // no "1 of 3" and no level: more mountains will be added
            ]),
          ),
        ]),
      ),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          // the picture fits the space left (keeping its shape), so the screen never scrolls
          final vb = Content.mountainViewBox;
          final scale = (box.maxWidth / vb[0]) < (box.maxHeight / vb[1]) ? box.maxWidth / vb[0] : box.maxHeight / vb[1];
          final h = vb[1] * scale;
          final small = h < 420; // short phones: slightly smaller dots and Yimi
          final disc = small ? 32.0 : 44.0;
          return Center(
            child: SizedBox(
              width: vb[0] * scale,
              height: h,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(child: SvgPicture.asset(DailyLessonConfig.mountainSvg, fit: BoxFit.fill)),
                // the walked part of the trail, in gold (the rest of the trail stays pale and dashed in the picture)
                if (steps != null && step > 0)
                  Positioned.fill(child: CustomPaint(painter: _WalkedTrail(Content.mountainPath, Content.mountainStepAt[step - 1], scale))),
                if (steps != null)
                  for (var k = 0; k < 30; k++)
                    if (k + 1 != step) _dot(k + 1, step, steps![k][0] * scale, steps![k][1] * scale, small),
                // Yimi on a white disc sitting ON today's step, with the step number in a gold tag under him
                if (steps != null && step > 0)
                  Positioned(
                    left: steps![step - 1][0] * scale - disc / 2,
                    top: steps![step - 1][1] * scale - disc / 2,
                    child: SizedBox(
                      width: disc,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: disc, height: disc,
                          clipBehavior: Clip.antiAlias,
                          alignment: Alignment.bottomCenter,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: Color(0xFFFFC21A), spreadRadius: 3), BoxShadow(color: Color(0x4D280A32), blurRadius: 10, offset: Offset(0, 5))],
                          ),
                          child: Transform.translate(offset: Offset(0, disc * .09), child: Yimi(step == 30 ? 'streak' : 'hello', width: disc * .9)),
                        ),
                        Transform.translate(
                          offset: const Offset(0, -7),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            decoration: BoxDecoration(color: const Color(0xFFFFC21A), borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 2)),
                            child: Text('$step', style: TextStyle(fontFamily: Y.en, fontSize: small ? 9 : 11, fontWeight: FontWeight.w900, color: const Color(0xFF3B1442))),
                          ),
                        ),
                      ]),
                    ),
                  ),
              ]),
            ),
          );
        }),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 20, offset: Offset(0, -6))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(step == 0 ? 'Your climb starts with lesson 1' : widget.justClimbed ? 'Step $step climbed!' : "You're on step $step of 30", style: Y.h2),
          const SizedBox(height: 12),
          if (showHelp)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Y.soft, borderRadius: BorderRadius.circular(18)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.flag_rounded, color: Y.purple),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.get('mountain_help').en, style: const TextStyle(fontFamily: Y.en, fontSize: 14, fontWeight: FontWeight.w800, color: Y.purpleDark)),
                    const SizedBox(height: 3),
                    Text(t.get('mountain_help').am, style: Y.amSub),
                  ]),
                ),
              ]),
            )
          else
            Text(30 - step > 0 ? '${30 - step} more lessons to the flag. One lesson opens each day.' : 'You reached the flag! The next mountain starts tomorrow.',
                style: Y.sub),
          const SizedBox(height: 14),
          YButton(widget.justClimbed ? 'Back to home' : 'OK', onTap: widget.onBack),
          if (widget.justClimbed && widget.onRepeat != null)
            TextButton.icon(
              onPressed: widget.onRepeat,
              icon: const Icon(Icons.replay_rounded, color: Y.purple, size: 18),
              label: Text(t.get('repeat').en, style: const TextStyle(fontFamily: Y.en, fontWeight: FontWeight.w900, color: Y.purple, fontSize: 15)),
            ),
        ]),
      ),
    ]);
  }

  Widget _dot(int n, int step, double x, double y, bool small) {
    final today = n == step, done = n < step;
    final size = today ? (small ? 27.0 : 32.0) : (small ? 19.0 : 22.0);
    return Positioned(
      left: x - size / 2,
      top: y - size / 2,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // done: gold (on the gold trail) · ahead: white. Today is Yimi himself.
          color: done ? const Color(0xFFFFC21A) : const Color(0xEBFFFFFF),
          boxShadow: [BoxShadow(color: done ? const Color(0xFFC98E00) : const Color(0x404A0F44), offset: const Offset(0, 2))],
        ),
        child: Text('$n',
            style: TextStyle(fontFamily: Y.en, fontSize: today ? (small ? 11 : 12) : (small ? 8.5 : 9.5), fontWeight: FontWeight.w900,
                color: done ? const Color(0xFF5A1753) : const Color(0xFF8A4E92))),
      ),
    );
  }
}

/// Opens the mountain on its own page (from the chip on the home page).
class MountainPage extends StatelessWidget {
  final Course course;
  final int day;
  const MountainPage({super.key, required this.course, required this.day});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Y.bg,
        body: SafeArea(child: MountainView(course: course, day: day, justClimbed: false, onBack: () => Navigator.of(context).pop())),
      );
}

/// Draws the walked part of the trail in gold, from the foot of the mountain to today's step.
class _WalkedTrail extends CustomPainter {
  final List<List<double>> path;
  final int end;
  final double scale;
  _WalkedTrail(this.path, this.end, this.scale);

  @override
  void paint(Canvas canvas, Size size) {
    if (path.isEmpty) return;
    final p = Path()..moveTo(path[0][0] * scale, path[0][1] * scale);
    for (var i = 1; i <= end && i < path.length; i++) {
      p.lineTo(path[i][0] * scale, path[i][1] * scale);
    }
    final w = 7 * scale;
    canvas.drawPath(p.shift(Offset(0, 1.2 * scale)), Paint()
      ..color = const Color(0xFFD99A00)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
    canvas.drawPath(p, Paint()
      ..color = const Color(0xFFFFC21A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_WalkedTrail old) => old.end != end || old.scale != scale;
}
