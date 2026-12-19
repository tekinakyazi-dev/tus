import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// Yuvarlak köşeli, ince kenarlıklı kart. Dokunulabilir.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.onLongPress,
    this.color,
    this.gradient,
    this.radius = 22,
    this.border = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Gradient? gradient;
  final double radius;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border && gradient == null ? BorderSide(color: p.border) : BorderSide.none,
    );
    Widget inner = InkWell(onTap: onTap, onLongPress: onLongPress, child: Padding(padding: padding, child: child));
    if (gradient != null) inner = Ink(decoration: BoxDecoration(gradient: gradient), child: inner);
    final card = Material(
      color: gradient == null ? (color ?? p.surface) : Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: inner,
    );
    return margin == null ? card : Padding(padding: margin!, child: card);
  }
}

/// Renkli, yumuşak arka planlı ikon kutusu.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, required this.color, this.size = 44, this.filled = false});
  final IconData icon;
  final Color color;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final dark = context.pal.isDark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: filled ? color : color.withAlpha(dark ? 52 : 30),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.5, color: filled ? Colors.white : color),
    );
  }
}

class PillTag extends StatelessWidget {
  const PillTag(this.text, {super.key, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(context.pal.isDark ? 50 : 28),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

/// İnce, yuvarlak uçlu ilerleme çubuğu.
class SoftBar extends StatelessWidget {
  const SoftBar({super.key, required this.value, required this.color, this.height = 6, this.track});
  final double value;
  final Color color;
  final double height;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: track ?? color.withAlpha(context.pal.isDark ? 45 : 28),
        borderRadius: BorderRadius.circular(height),
      ),
      child: FractionallySizedBox(
        widthFactor: _clamp01(value),
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
        ),
      ),
    );
  }
}

/// Yuvarlak uçlu, isteğe bağlı renk geçişli ilerleme halkası.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 120,
    this.stroke = 12,
    this.color = AppColors.primary,
    this.track,
    this.gradient,
    this.child,
  });

  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Color? track;
  final List<Color>? gradient;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(
          value: _clamp01(value),
          stroke: stroke,
          color: color,
          track: track ?? context.pal.surface2,
          gradient: gradient,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.stroke, required this.color, required this.track, this.gradient});
  final double value, stroke;
  final Color color, track;
  final List<Color>? gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    if (value <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    if (gradient != null && gradient!.length > 1) {
      arc.shader = SweepGradient(
        colors: gradient!,
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    } else {
      arc.color = color;
    }
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track || old.stroke != stroke;
}

/// Büyük sayfa başlığı (iOS "large title" tarzı).
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 0, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle != null) Text(subtitle!, style: tt.labelMedium),
                if (subtitle != null) const SizedBox(height: 2),
                Text(title, style: tt.headlineLarge),
              ],
            ),
          ),
          for (final a in actions) Padding(padding: const EdgeInsets.only(left: 8), child: a),
        ],
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton(this.icon, {super.key, required this.onTap, this.tooltip, this.filled = false, this.size = 44});
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final btn = Material(
      color: filled ? AppColors.primary : p.surface,
      shape: CircleBorder(side: filled ? BorderSide.none : BorderSide(color: p.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.5, color: filled ? Colors.white : p.text),
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.trailingText});
  final String text;
  final Widget? trailing;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 24, 2, 12),
      child: Row(
        children: [
          Expanded(child: Text(text, style: tt.titleLarge)),
          if (trailingText != null) Text(trailingText!, style: tt.labelMedium),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Yuvarlak, animasyonlu tamamlandı işareti.
class CheckCircle extends StatelessWidget {
  const CheckCircle({super.key, required this.done, this.onTap, this.size = 28});
  final bool done;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? AppColors.green : Colors.transparent,
          border: Border.all(color: done ? AppColors.green : context.pal.muted.withAlpha(120), width: 2),
        ),
        child: done ? Icon(Icons.check_rounded, size: size * 0.64, color: Colors.white) : null,
      ),
    );
  }
}

/// İki-üç seçenekli kayan seçim çubuğu.
class PillToggle<T> extends StatelessWidget {
  const PillToggle({super.key, required this.options, required this.value, this.onChanged});
  final List<(T, String, IconData?)> options;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          for (final (v, label, icon) in options)
            Expanded(
              child: GestureDetector(
                onTap: onChanged == null ? null : () => onChanged!(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: v == value
                      ? BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withAlpha(p.isDark ? 60 : 14), blurRadius: 10, offset: const Offset(0, 2)),
                          ],
                        )
                      : null,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 18, color: v == value ? p.text : p.muted),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        label,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: onChanged == null && v != value ? p.muted.withAlpha(120) : (v == value ? p.text : p.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Seçilebilir hap şeklinde filtre/seçim düğmesi.
class ChoicePill extends StatelessWidget {
  const ChoicePill({super.key, required this.label, required this.selected, required this.onTap, this.color, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? AppColors.primary;
    final fg = selected ? (color == null ? Colors.white : c) : p.text;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? (color == null ? c : c.withAlpha(p.isDark ? 55 : 30)) : p.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? (color == null ? c : c.withAlpha(120)) : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 16, color: selected ? fg : (color ?? p.muted)), const SizedBox(width: 6)],
            Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: fg)),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.text, this.color = AppColors.primary});
  final IconData icon;
  final String title;
  final String? text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          IconBadge(icon, color: color, size: 64),
          const SizedBox(height: 14),
          Text(title, style: tt.titleMedium, textAlign: TextAlign.center),
          if (text != null) ...[
            const SizedBox(height: 6),
            Text(text!, style: tt.bodySmall?.copyWith(height: 1.5), textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}

class NavItem {
  const NavItem(this.icon, this.activeIcon, this.label, {this.badge = 0, this.dot = false});
  final IconData icon, activeIcon;
  final String label;
  final int badge;
  final bool dot;
}

/// Ekranın altında yüzen, yuvarlak köşeli menü.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({super.key, required this.index, required this.onTap, required this.items});
  final int index;
  final ValueChanged<int> onTap;
  final List<NavItem> items;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: p.border),
            boxShadow: [
              BoxShadow(color: Colors.black.withAlpha(p.isDark ? 90 : 22), blurRadius: 28, offset: const Offset(0, 10)),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(child: _NavButton(item: items[i], selected: i == index, onTap: () => onTap(i))),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.onTap});
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = selected ? AppColors.primary : p.muted;
    Widget icon = Icon(selected ? item.activeIcon : item.icon, color: c, size: 24);
    if (item.badge > 0 || item.dot) {
      icon = Badge(
        isLabelVisible: true,
        backgroundColor: AppColors.orange,
        label: item.badge > 0 ? Text('${item.badge}') : null,
        smallSize: 8,
        child: icon,
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withAlpha(p.isDark ? 50 : 24) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(item.label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: c)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
