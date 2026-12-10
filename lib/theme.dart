import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'premium.dart' show kPremiumCurve;

/// Press feedback: fast enough to feel instant. Transform only — never layout.
/// Lives here (not premium.dart) so the theme does not depend on a widget file.
const kMotionPress = Duration(milliseconds: 120);

/// Standard state transition (expands, fades, swaps).
const kMotionStandard = Duration(milliseconds: 220);

/// X (Lights Out) + TikTok Shop design system for Ghosst.
class AppColors {
  AppColors._();

  // X Lights Out canvas, tonal surfaces, and 1px hairline dividers.
  static const Color bg = Color(0xFF000000);
  static const Color bgSoft = Color(0xFF0D0F12);
  static const Color surface = Color(0xFF16181C);
  static const Color surfaceHigh = Color(0xFF202327);
  static const Color border = Color(0xFF2F3336);
  static const Color primary = Color(0xFF1D9BF0);
  static const Color primaryDeep = Color(0xFF1A8CD8);
  static const Color cyan = Color(0xFF1D9BF0);
  static const Color gold = Color(0xFFF59E0B);
  static const Color green = Color(0xFF00BA7C);
  static const Color red = Color(0xFFF43F5E);
  static const Color text = Color(0xFFE7E9EA);
  static const Color textDim = Color(0xFF8B98A5);

  // TikTok Shop / Rewards accents — primary CTAs on Store & Earn.
  static const Color tiktokCoral = Color(0xFFFE2C55);
  static const Color tiktokCyan = Color(0xFF25F4EE);
}

const Gradient kNeonGradient = LinearGradient(
  colors: [Color(0xFF1D9BF0), Color(0xFF1A8CD8)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

const Gradient kTealGradient = LinearGradient(
  colors: [Color(0xFF16181C), Color(0xFF202327)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

const Gradient kGoldGradient = LinearGradient(
  colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// Spacing scale — every gap is one of these, never a magic number.
class AppSpace {
  AppSpace._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 48;
}

/// Radius scale — tight inner elements, soft containers.
class AppRadius {
  AppRadius._();

  static const double chip = 8;
  static const double input = 12;
  static const double button = 16;
  static const double card = 22;
  static const double hero = 28;
  static const double pill = 999;
}

/// Icon scale — one size per hierarchy level, never ad-hoc numbers.
class AppIcon {
  AppIcon._();

  static const double xs = 13;
  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 30;
}

/// Minimum touch target (Android 48dp / iOS 44pt) — hit areas must reach
/// this even when the visual is smaller. Use SizedBox/Container constraints.
const double kTouchMin = 48;

/// Type scale. Sizes, weights, heights and tracking are set here once so the
/// app reads as one deliberate type system, not per-screen guesses.
///
/// Numbers (coins, keys, timers, prices) use [figure] — JetBrainsMono with
/// tabular figures so columns of digits never jitter.
class AppText {
  AppText._();

  static const String _sans = 'SpaceGrotesk';
  static const String _mono = 'JetBrainsMono';

  static const TextStyle display = TextStyle(
    fontFamily: _sans,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    height: 1.05,
    letterSpacing: -1.0,
    color: AppColors.text,
  );

  static const TextStyle headline = TextStyle(
    fontFamily: _sans,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    height: 1.08,
    letterSpacing: -0.6,
    color: AppColors.text,
  );

  static const TextStyle title = TextStyle(
    fontFamily: _sans,
    fontSize: 19,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.3,
    color: AppColors.text,
  );

  static const TextStyle subtitle = TextStyle(
    fontFamily: _sans,
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: AppColors.text,
  );

  static const TextStyle body = TextStyle(
    fontFamily: _sans,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: AppColors.text,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: _sans,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
    color: AppColors.textDim,
  );

  /// Uppercase, wide-tracked eyebrow above sections.
  static const TextStyle label = TextStyle(
    fontFamily: _sans,
    fontSize: 11.5,
    fontWeight: FontWeight.w800,
    height: 1.2,
    letterSpacing: 2,
    color: AppColors.cyan,
  );

  static const TextStyle figure = TextStyle(
    fontFamily: _mono,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.2,
    color: AppColors.text,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

enum AppAppearance { lightsOut, dim, light }

class AppThemeController {
  AppThemeController._();

  static final ValueNotifier<AppAppearance> current =
      ValueNotifier<AppAppearance>(AppAppearance.lightsOut);

  static void set(AppAppearance mode) {
    if (current.value != mode) current.value = mode;
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData forAppearance(AppAppearance mode) {
    switch (mode) {
      case AppAppearance.lightsOut:
        return dark;
      case AppAppearance.dim:
        return dark.copyWith(
          scaffoldBackgroundColor: const Color(0xFF15202B),
          canvasColor: const Color(0xFF15202B),
          cardColor: const Color(0xFF1E2732),
          dividerColor: const Color(0xFF38444D),
          colorScheme: dark.colorScheme.copyWith(
            surface: const Color(0xFF1E2732),
            surfaceContainerHighest: const Color(0xFF273340),
            outline: const Color(0xFF38444D),
          ),
          appBarTheme: dark.appBarTheme.copyWith(
            backgroundColor: const Color(0xFF15202B),
          ),
        );
      case AppAppearance.light:
        final base = ThemeData(
          brightness: Brightness.light,
          useMaterial3: true,
          fontFamily: 'SpaceGrotesk',
        );
        return base.copyWith(
          pageTransitionsTheme: const PageTransitionsTheme(
            builders: {TargetPlatform.android: ZoomPageTransitionsBuilder()},
          ),
          scaffoldBackgroundColor: Colors.white,
          canvasColor: Colors.white,
          cardColor: const Color(0xFFF7F9F9),
          dividerColor: const Color(0xFFEFF3F4),
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            secondary: AppColors.tiktokCoral,
            onSecondary: Colors.white,
            surface: Color(0xFFF7F9F9),
            onSurface: Color(0xFF0F1419),
            outline: Color(0xFFEFF3F4),
            error: AppColors.red,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Color(0xFF0F1419),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
          ),
        );
    }
  }

  static ThemeData get dark {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'SpaceGrotesk',
    );
    return base.copyWith(
      // Flutter 3.47's Android default (PredictiveBackPageTransitionsBuilder)
      // crashed on route pop: `_dependents.isEmpty` assertion, then duplicate
      // GlobalKey, then a truncated tree. Keep the stable zoom transition
      // until the framework regression is fixed.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: ZoomPageTransitionsBuilder()},
      ),
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.primary,
        onPrimary: Colors.white,
        secondary: AppColors.cyan,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        error: AppColors.red,
        outline: AppColors.border,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.text,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.text,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shadowColor: AppColors.primary.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: AppColors.primary.withValues(alpha: 0.16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.hero),
          side: const BorderSide(color: AppColors.border),
        ),
        titleTextStyle: AppText.title,
        contentTextStyle: AppText.body.copyWith(color: AppColors.textDim),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.hero),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: Colors.transparent,
        indicatorShape: null,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.primary : AppColors.textDim,
            size: 24,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppText.caption.copyWith(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.primary : AppColors.textDim,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceHigh.withValues(alpha: 0.55),
        hintStyle: AppText.caption,
        labelStyle: AppText.caption,
        prefixIconColor: AppColors.textDim,
        suffixIconColor: AppColors.textDim,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.lg,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.red, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.xl,
            vertical: AppSpace.lg,
          ),
          textStyle: AppText.subtitle.copyWith(fontSize: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.cyan,
          textStyle: AppText.caption.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surface,
        contentTextStyle: AppText.caption.copyWith(
          color: AppColors.text,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: AppColors.primary,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
      ),
      textTheme: base.textTheme.copyWith(
        displayLarge: AppText.display,
        displayMedium: AppText.display.copyWith(fontSize: 30),
        headlineLarge: AppText.headline,
        headlineMedium: AppText.headline.copyWith(fontSize: 22),
        headlineSmall: AppText.headline.copyWith(fontSize: 20),
        titleLarge: AppText.title,
        titleMedium: AppText.subtitle,
        titleSmall: AppText.subtitle.copyWith(fontSize: 14),
        bodyLarge: AppText.body.copyWith(fontSize: 15),
        bodyMedium: AppText.body,
        bodySmall: AppText.caption,
        labelLarge: AppText.subtitle.copyWith(fontWeight: FontWeight.w700),
        labelMedium: AppText.caption.copyWith(fontWeight: FontWeight.w600),
        labelSmall: AppText.label,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.textDim,
        textColor: AppColors.text,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
      iconTheme: const IconThemeData(color: AppColors.textDim),
    );
  }
}

/// Circular brand emblem — renders the Ghosst logo asset with a neon glow.
/// [fontSize] is retained for API compatibility and is unused.
class LogoBadge extends StatelessWidget {
  const LogoBadge({super.key, this.size = 40, this.fontSize = 20});

  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    // Decorative — always paired with adjacent "Ghosst"/"GHOSST" text.
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.34),
              blurRadius: size * 0.45,
              spreadRadius: 1,
            ),
            // Inner top highlight — light comes from above.
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.10),
              offset: const Offset(0, 1),
              blurRadius: 1,
              blurStyle: BlurStyle.inner,
            ),
          ],
        ),
        child: ClipOval(
          child: Image.asset(
            'assets/images/logo.jpg',
            fit: BoxFit.cover,
            // 2x retina — the 250KB source decoded at full size for a 28px badge
            // on every frame of the app bar / nav.
            cacheWidth: (size * 2).round(),
            cacheHeight: (size * 2).round(),
            errorBuilder: (context, error, stackTrace) => Container(
              decoration: const BoxDecoration(
                gradient: kNeonGradient,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                'G',
                style: TextStyle(
                  color: const Color(0xFF04212A),
                  fontSize: fontSize,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text filled with a neon gradient (via shader mask).
class GradientText extends StatelessWidget {
  const GradientText(
    this.text, {
    super.key,
    this.style,
    this.gradient = kNeonGradient,
  });

  final String text;
  final TextStyle? style;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => gradient.createShader(bounds),
      blendMode: BlendMode.srcIn,
      child: Text(
        text,
        style: (style ?? const TextStyle()).copyWith(color: Colors.white),
      ),
    );
  }
}

/// Gradient CTA button with neon glow. Disabled when [onPressed] is null.
class NeonButton extends StatefulWidget {
  const NeonButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.gradient = kNeonGradient,
    this.expand = false,
    this.outline = false,
    this.dense = false,
    this.glow = true,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Gradient gradient;
  final bool expand;
  final bool outline;
  final bool dense;
  final bool glow;

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final outline = widget.outline;
    final radius = BorderRadius.circular(AppRadius.button);
    final decoration = BoxDecoration(
      gradient: enabled && !outline ? widget.gradient : null,
      color: enabled
          ? (outline ? Colors.transparent : null)
          : AppColors.surfaceHigh.withValues(alpha: 0.55),
      borderRadius: radius,
      border: Border.all(
        color: enabled && !outline
            ? Colors.transparent
            : (outline && enabled
                  ? Colors.white.withValues(alpha: 0.16)
                  : AppColors.border),
      ),
      boxShadow: enabled && !outline
          ? [
              if (widget.glow)
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  blurRadius: 14,
                  spreadRadius: -6,
                  offset: const Offset(0, 4),
                ),
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.08),
                offset: const Offset(0, 1),
                blurRadius: 1,
                blurStyle: BlurStyle.inner,
              ),
            ]
          : null,
    );

    final content = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: radius,
        onTap: widget.onPressed,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        child: Padding(
          padding: widget.dense
              ? const EdgeInsets.symmetric(
                  horizontal: AppSpace.lg,
                  vertical: AppSpace.sm + 2,
                )
              : const EdgeInsets.symmetric(
                  horizontal: AppSpace.xl,
                  vertical: AppSpace.lg,
                ),
          child: DefaultTextStyle(
            style: AppText.subtitle.copyWith(
              fontSize: widget.dense ? 13.5 : 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
              color: outline
                  ? (enabled ? AppColors.text : AppColors.textDim)
                  : (enabled ? Colors.white : AppColors.textDim),
            ),
            textAlign: TextAlign.center,
            child: widget.child,
          ),
        ),
      ),
    );

    final button = AnimatedScale(
      scale: _down && enabled ? 0.98 : 1,
      duration: kMotionPress,
      curve: kPremiumCurve,
      child: DecoratedBox(decoration: decoration, child: content),
    );
    if (widget.expand) return SizedBox(width: double.infinity, child: button);
    return button;
  }
}

/// Elevated card with subtle surface gradient and optional neon glow.
class GlowCard extends StatelessWidget {
  const GlowCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.glow = false,
    this.onTap,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool glow;
  final VoidCallback? onTap;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    Widget content = child;
    if (onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: radius, onTap: onTap, child: content),
      );
    }
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? AppColors.surface : null,
        gradient: gradient,
        borderRadius: radius,
        border: Border.all(color: AppColors.border),
      ),
      child: content,
    );
  }
}

/// Small rounded status/price pill with icon.
class NeonPill extends StatelessWidget {
  const NeonPill({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.40)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: AppIcon.xs, color: color),
          ),
          const SizedBox(width: AppSpace.xs),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gold gradient coin balance pill (app bar).
class CoinPill extends StatelessWidget {
  const CoinPill({
    super.key,
    required this.coins,
    this.onTap,
    this.compact = false,
  });

  final int coins;
  final VoidCallback? onTap;
  final bool compact;

  String get _label {
    if (!compact || coins < 1000) return '$coins';
    if (coins >= 1000000000) {
      return '${(coins / 1000000000).toStringAsFixed(coins < 10000000000 ? 1 : 0)}B';
    }
    if (coins >= 1000000) {
      return '${(coins / 1000000).toStringAsFixed(coins < 10000000 ? 1 : 0)}M';
    }
    return '${(coins / 1000).toStringAsFixed(coins < 10000 ? 1 : 0)}K';
  }

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      constraints: compact ? const BoxConstraints(maxWidth: 84) : null,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : AppSpace.md,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.05),
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        _label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        // Tabular mono digits — the balance never wiggles as it counts.
        style: AppText.figure.copyWith(
          color: AppColors.gold,
          fontSize: compact ? 12 : 13.5,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
      ),
    );
    if (onTap == null) return pill;
    // 48dp hit area even though the visual pill is ~30dp tall.
    return Semantics(
      button: true,
      label: 'Wallet, $coins coins',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: kTouchMin,
          child: Center(child: pill),
        ),
      ),
    );
  }
}

/// Centered empty/error state with glowing icon.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.12),
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.10),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.30),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.16),
                      blurRadius: 24,
                      spreadRadius: -8,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ExcludeSemantics(
                  child: Icon(icon, size: AppIcon.xl, color: AppColors.primary),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Text(
              title,
              style: AppText.title.copyWith(fontSize: 17),
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpace.sm),
              Text(
                message!,
                style: AppText.caption,
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpace.xl),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Small uppercase cyan section label.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.maxLines, this.overflow});

  final String text;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm, top: AppSpace.xs),
      child: Text(
        text.toUpperCase(),
        maxLines: maxLines,
        overflow: overflow,
        style: AppText.label,
      ),
    );
  }
}
