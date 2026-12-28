import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'content.dart';
import 'models.dart';

/// Colours and shared pieces, matching the preview and the design canvas.
class Y {
  static const bg = Color(0xFFFCF8FF);
  static const card = Colors.white;
  static const ink = Color(0xFF2A1830);
  static const mute = Color(0xFF6B5A70);
  static const faint = Color(0xFFA898AD);
  static const line = Color(0xFFEBDDF1);
  static const soft = Color(0xFFF4EAFA);
  static const purple = Color(0xFF9A288D);
  static const purpleDark = Color(0xFF6A1A62);
  static const violet = Color(0xFF6A1B9A);
  static const yellow = Color(0xFFFFD23F);
  static const yellowDark = Color(0xFFD9A400);
  static const ok = Color(0xFFE3F7EC);
  static const okBorder = Color(0xFF2FB36E);
  static const okText = Color(0xFF16613B);
  static const warn = Color(0xFFFFF6D8);
  static const warnBorder = Color(0xFFF2C94C);
  static const warnText = Color(0xFF6E4600);
  static const wrong = Color(0xFFFDEDED);
  static const wrongBorder = Color(0xFFEF8B8B);
  static const wrongText = Color(0xFF9B2C2C);

  /// Nunito for English (as in the app), Noto Sans Ethiopic for Amharic.
  static const en = 'Nunito';
  static const am = 'NotoSansEthiopic';

  static TextStyle h1 = const TextStyle(fontFamily: en, fontSize: 25, fontWeight: FontWeight.w900, color: ink, height: 1.2);
  static TextStyle h2 = const TextStyle(fontFamily: en, fontSize: 19, fontWeight: FontWeight.w900, color: ink, height: 1.25);
  static TextStyle body = const TextStyle(fontFamily: en, fontSize: 16, fontWeight: FontWeight.w800, color: ink, height: 1.35);
  static TextStyle sub = const TextStyle(fontFamily: en, fontSize: 14, fontWeight: FontWeight.w700, color: mute);
  static TextStyle amSub = const TextStyle(fontFamily: am, fontSize: 13, fontWeight: FontWeight.w600, color: mute);
  static TextStyle label = const TextStyle(fontFamily: en, fontSize: 11, fontWeight: FontWeight.w900, color: purple, letterSpacing: .6);

  static const speakerColors = {
    'selam': Color(0xFFE2557B), 'liya': Color(0xFFE07B00), 'almaz': Color(0xFF7B5CD6), 'emma': Color(0xFF2E8BC0),
    'hanna': Color(0xFF0E9F7E), 'grace': Color(0xFFC2410C), 'mira': Color(0xFF9333EA), 'dawit': Color(0xFF2563EB),
    'robel': Color(0xFF475569), 'yonas': Color(0xFF16A34A), 'haile': Color(0xFFB45309), 'peter': Color(0xFF0F766E),
    'sam': Color(0xFFDB2777),
  };
}

/// The big chunky button used everywhere (purple, yellow, green or outline).
class YButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color color;
  final Color shadow;
  final Color textColor;
  final IconData? icon;
  final bool trailing;
  const YButton(this.text,
      {super.key, this.onTap, this.color = Y.purple, this.shadow = Y.purpleDark, this.textColor = Colors.white, this.icon, this.trailing = false});
  const YButton.yellow(this.text, {super.key, this.onTap, this.icon, this.trailing = false})
      : color = Y.yellow, shadow = Y.yellowDark, textColor = Y.ink;
  const YButton.green(this.text, {super.key, this.onTap, this.icon, this.trailing = false})
      : color = Y.okBorder, shadow = const Color(0xFF1D7F4C), textColor = Colors.white;
  /// White button on a coloured background (the right/wrong tray)
  const YButton.white(this.text, {super.key, this.onTap, this.icon, this.trailing = false, required this.textColor, required this.shadow})
      : color = Colors.white;
  const YButton.red(this.text, {super.key, this.onTap, this.icon, this.trailing = false})
      : color = const Color(0xFFE35D5D), shadow = const Color(0xFFA83A3A), textColor = Colors.white;
  const YButton.outline(this.text, {super.key, this.onTap, this.icon, this.trailing = false})
      : color = Colors.white, shadow = Y.line, textColor = Y.purple;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final ic = icon == null ? null : Icon(icon, size: 22, color: enabled ? textColor : Y.faint);
    return Semantics(
      button: true,
      enabled: enabled,
      label: text,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            color: enabled ? color : Y.line,
            borderRadius: BorderRadius.circular(18),
            border: color == Colors.white ? Border.all(color: Y.line, width: 2) : null,
            boxShadow: enabled ? [BoxShadow(color: shadow, offset: const Offset(0, 5))] : null,
          ),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (ic != null && !trailing) ...[ic, const SizedBox(width: 8)],
            Flexible(
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: Y.en, fontSize: 18, fontWeight: FontWeight.w900, color: enabled ? textColor : Y.faint)),
            ),
            if (ic != null && trailing) ...[const SizedBox(width: 8), ic],
          ]),
        ),
      ),
    );
  }
}

class YChip extends StatelessWidget {
  final String text;
  final bool old; // "From yesterday" style
  const YChip(this.text, {super.key, this.old = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(color: old ? Y.warn : Y.soft, borderRadius: BorderRadius.circular(99)),
        child: Text(text.toUpperCase(),
            style: TextStyle(fontFamily: Y.en, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .5, color: old ? Y.warnText : Y.purple)),
      );
}

/// The instruction box: what to do on this screen, in English and Amharic.
class HelpBox extends StatelessWidget {
  final Bilingual text;
  const HelpBox(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Y.soft, borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: Y.purple),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text.en, style: const TextStyle(fontFamily: Y.en, fontSize: 14, fontWeight: FontWeight.w800, color: Y.purpleDark)),
              const SizedBox(height: 2),
              Text(text.am, style: Y.amSub),
            ]),
          ),
        ]),
      );
}

/// A sentence whose words light up as the audio speaks them.
class SpokenText extends StatelessWidget {
  final String text;
  final Stream<int>? word; // null = no highlighting (this sentence isn't playing)
  final TextStyle style;
  final TextAlign align;
  final Color highlight;
  const SpokenText(this.text, {super.key, this.word, required this.style, this.align = TextAlign.start, this.highlight = Y.yellow});

  @override
  Widget build(BuildContext context) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    Widget build(int on) => Text.rich(
          TextSpan(children: [
            for (var i = 0; i < words.length; i++)
              TextSpan(text: i < words.length - 1 ? '${words[i]} ' : words[i], style: i == on ? TextStyle(backgroundColor: highlight) : null),
          ]),
          style: style,
          textAlign: align,
        );
    if (word == null) return build(-1);
    return StreamBuilder<int>(stream: word, initialData: -1, builder: (_, s) => build(s.data ?? -1));
  }
}

class Picture extends StatelessWidget {
  final String name;
  final double size;
  const Picture(this.name, {super.key, this.size = 132});
  @override
  Widget build(BuildContext context) => SvgPicture.asset(DailyLessonConfig.picture(name), width: size, height: size);
}

class Yimi extends StatelessWidget {
  final String pose; // hello, yay, streak, learning, speaking, thinking, oops, sleepy
  final double width;
  /// true when Yimi sits on a purple card: a light disc behind him so he never blends into the purple.
  final bool halo;
  const Yimi(this.pose, {super.key, this.width = 180, this.halo = false});
  @override
  Widget build(BuildContext context) {
    final h = width * 362 / 300;
    final svg = SvgPicture.asset(DailyLessonConfig.yimi(pose), width: width, height: h);
    if (!halo) return svg;
    final d = width * .94;
    return SizedBox(
      width: width,
      height: h,
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          top: h * .58 - d / 2,
          child: Container(
            width: d, height: d,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFFF3FB),
              border: Border.all(color: Colors.white.withOpacity(.3), width: d * .06),
              boxShadow: const [BoxShadow(color: Color(0x592D0032), blurRadius: 10, offset: Offset(0, 6))],
            ),
          ),
        ),
        svg,
      ]),
    );
  }
}

class Avatar extends StatelessWidget {
  final String speakerKey;
  final Speaker speaker;
  final double size;
  const Avatar(this.speakerKey, this.speaker, {super.key, this.size = 30});
  @override
  Widget build(BuildContext context) {
    final name = speaker.name.replaceFirst(RegExp(r'^(Mr\.|Mrs\.)\s*'), '');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: Y.speakerColors[speakerKey] ?? const Color(0xFF8E7A96)),
      child: Text(name.isEmpty ? '?' : name[0],
          style: TextStyle(fontFamily: Y.en, color: Colors.white, fontWeight: FontWeight.w900, fontSize: size * .42)),
    );
  }
}

/// The X button + the Learn / Practice / Talk progress bars at the top of each lesson screen.
class LessonHeader extends StatelessWidget {
  final List<String> steps; // labels, e.g. ['Learn','Practice','Talk']
  final int current;
  final double fraction; // 0..1 inside the current step
  final VoidCallback onClose;
  const LessonHeader({super.key, required this.steps, required this.current, required this.fraction, required this.onClose});

  @override
  Widget build(BuildContext context) => Row(children: [
        Semantics(
          button: true,
          label: 'Leave the lesson',
          child: GestureDetector(
            onTap: onClose,
            child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Y.line, offset: Offset(0, 2))]),
                child: const Icon(Icons.close_rounded, color: Y.mute)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(children: [
            Row(children: [
              for (var k = 0; k < steps.length; k++) ...[
                if (k > 0) const SizedBox(width: 5),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: LinearProgressIndicator(
                      minHeight: 10,
                      value: k < current ? 1 : k == current ? fraction : 0,
                      backgroundColor: Y.line,
                      color: Y.purple,
                    ),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 5),
            Row(children: [
              for (var k = 0; k < steps.length; k++)
                Expanded(
                    child: Text(steps[k],
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: Y.en, fontSize: 11, fontWeight: FontWeight.w900, color: k == current ? Y.purple : Y.faint))),
            ]),
          ]),
        ),
      ]);
}
