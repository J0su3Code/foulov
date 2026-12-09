import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Couleurs de FouLove, direction « Clarté » (comme le site) : du blanc, du noir, des gris, et un seul rouge.
/// Le rouge est réservé à ce qui compte : tes bulles, l'envoi, ce qui attend d'être lu, l'onglet ouvert.
/// Police : Inter (et Inter Display pour les grands titres), embarquée dans `assets/fonts`.
abstract final class FouLovColors {
  /// Le rouge FouLove (#E0123A sur le site).
  static const rouge = Color(0xFFE0123A);

  // Jour
  static const blanc = Color(0xFFFFFFFF);
  static const gris = Color(0xFFF4F4F6); // fonds secondaires, bulles reçues, champs
  static const grisFonce = Color(0xFFEAEAEE); // appui, sélection
  static const ligne = Color(0xFFE6E6EA);
  static const encre = Color(0xFF0E0E10);
  static const discret = Color(0xFF66666E);
  static const rose = Color(0xFFFDECEF); // fond teinté de rouge, très léger

  // Nuit
  static const noir = Color(0xFF0B0B0C);
  static const nuit1 = Color(0xFF161618); // feuilles, menus
  static const nuit2 = Color(0xFF1E1E21); // bulles reçues, champs
  static const nuit3 = Color(0xFF29292D); // appui, sélection
  static const ligneNuit = Color(0xFF2A2A2F);
  static const texteNuit = Color(0xFFF2F2F4);
  static const discretNuit = Color(0xFF9E9EA6);
  static const rougeNuit = Color(0xFFF0284D);
  static const roseNuit = Color(0xFF3A0F1A);
}

/// Couleurs propres à FouLove, au-delà du schéma Material : `context.love`.
@immutable
class Love extends ThemeExtension<Love> {
  const Love({
    required this.gold,
    required this.soft,
    required this.surface2,
    required this.pressed,
    required this.ok,
    required this.theirBubble,
    required this.onTheirBubble,
  });

  /// Or : flamme, capsules (rare).
  final Color gold;

  /// Fond teinté de rouge, très léger : ce qui est mis en avant sans crier.
  final Color soft;

  /// Second fond, un ton sous le fond de l'écran : champs, tuiles, bulles reçues.
  final Color surface2;

  /// Un ton de plus : appui, sélection.
  final Color pressed;

  /// « En ligne », confirmations.
  final Color ok;

  /// Bulles du partenaire.
  final Color theirBubble;
  final Color onTheirBubble;

  /// Anneau des instants non vus : rouge plein, comme l'anneau vert de WhatsApp.
  Gradient ring(ColorScheme cs) => SweepGradient(colors: [cs.primary, cs.primary]);

  static const jour = Love(
    gold: Color(0xFFE59A1A),
    soft: FouLovColors.rose,
    surface2: FouLovColors.gris,
    pressed: FouLovColors.grisFonce,
    ok: Color(0xFF1E9E5A),
    theirBubble: FouLovColors.gris,
    onTheirBubble: FouLovColors.encre,
  );

  static const nuit = Love(
    gold: Color(0xFFF2B54A),
    soft: FouLovColors.roseNuit,
    surface2: FouLovColors.nuit2,
    pressed: FouLovColors.nuit3,
    ok: Color(0xFF4CD08A),
    theirBubble: FouLovColors.nuit2,
    onTheirBubble: FouLovColors.texteNuit,
  );

  @override
  Love copyWith({
    Color? gold,
    Color? soft,
    Color? surface2,
    Color? pressed,
    Color? ok,
    Color? theirBubble,
    Color? onTheirBubble,
  }) => Love(
    gold: gold ?? this.gold,
    soft: soft ?? this.soft,
    surface2: surface2 ?? this.surface2,
    pressed: pressed ?? this.pressed,
    ok: ok ?? this.ok,
    theirBubble: theirBubble ?? this.theirBubble,
    onTheirBubble: onTheirBubble ?? this.onTheirBubble,
  );

  @override
  Love lerp(Love? other, double t) {
    if (other == null) return this;
    return Love(
      gold: Color.lerp(gold, other.gold, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      pressed: Color.lerp(pressed, other.pressed, t)!,
      ok: Color.lerp(ok, other.ok, t)!,
      theirBubble: Color.lerp(theirBubble, other.theirBubble, t)!,
      onTheirBubble: Color.lerp(onTheirBubble, other.onTheirBubble, t)!,
    );
  }
}

extension LoveContext on BuildContext {
  Love get love => Theme.of(this).extension<Love>()!;
  ColorScheme get cs => Theme.of(this).colorScheme;
  bool get night => Theme.of(this).brightness == Brightness.dark;
}

// Couleurs des bulles, fonds, motifs et thèmes de la conversation : voir features/chat/bubble_look.dart.

/// Fonds des instants texte (index partagé : ne jamais réordonner).
abstract final class MomentStyles {
  static const List<List<Color>> all = [
    [Color(0xFFE8417A), Color(0xFFF39C6B)],
    [Color(0xFF7B3FA8), Color(0xFFE8417A)],
    [Color(0xFF1A7F8E), Color(0xFF5C7CFA)],
    [Color(0xFFE07A2E), Color(0xFFF5B342)],
    [Color(0xFF2C1A3D), Color(0xFF7A2E5A)],
    [Color(0xFF237A55), Color(0xFF2EC4B6)],
  ];

  static List<Color> of(int i) => all[i.clamp(0, all.length - 1)];
}

/// Échelle de texte : peu de tailles, toujours les mêmes.
/// 28 grand titre · 20 titre de barre · 17 nom, titre de ligne · 15 texte · 13 secondaire · 11.5 légende.
abstract final class FouLovText {
  static const sans = 'Inter';
  static const display = 'InterDisplay';

  /// Chaque style nomme sa police : un style sans police retomberait sur Roboto (police du système), le thème
  /// ne la propage pas aux styles qu'on lui donne.
  static TextTheme theme(Color ink, Color muted) => TextTheme(
    displaySmall: TextStyle(
      fontFamily: display,
      fontSize: 34,
      height: 1.12,
      fontWeight: FontWeight.w700,
      letterSpacing: -.8,
      color: ink,
    ),
    headlineLarge: TextStyle(
      fontFamily: display,
      fontSize: 30,
      height: 1.15,
      fontWeight: FontWeight.w700,
      letterSpacing: -.6,
      color: ink,
    ),
    headlineMedium: TextStyle(
      fontFamily: display,
      fontSize: 28,
      height: 1.18,
      fontWeight: FontWeight.w700,
      letterSpacing: -.5,
      color: ink,
    ),
    headlineSmall: TextStyle(
      fontFamily: display,
      fontSize: 24,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -.4,
      color: ink,
    ),
    titleLarge: TextStyle(
      fontFamily: display,
      fontSize: 21,
      height: 1.25,
      fontWeight: FontWeight.w600,
      letterSpacing: -.3,
      color: ink,
    ),
    titleMedium: TextStyle(
      fontFamily: sans,
      fontSize: 17,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: -.2,
      color: ink,
    ),
    titleSmall: TextStyle(
      fontFamily: sans,
      fontSize: 15,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: -.1,
      color: ink,
    ),
    bodyLarge: TextStyle(
      fontFamily: sans,
      fontSize: 16,
      height: 1.4,
      fontWeight: FontWeight.w400,
      letterSpacing: -.1,
      color: ink,
    ),
    bodyMedium: TextStyle(
      fontFamily: sans,
      fontSize: 15,
      height: 1.4,
      fontWeight: FontWeight.w400,
      letterSpacing: -.1,
      color: ink,
    ),
    bodySmall: TextStyle(fontFamily: sans, fontSize: 13, height: 1.38, fontWeight: FontWeight.w400, color: muted),
    labelLarge: TextStyle(
      fontFamily: sans,
      fontSize: 15,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: -.1,
      color: ink,
    ),
    labelMedium: TextStyle(fontFamily: sans, fontSize: 13, height: 1.25, fontWeight: FontWeight.w500, color: ink),
    labelSmall: TextStyle(
      fontFamily: sans,
      fontSize: 11.5,
      height: 1.25,
      fontWeight: FontWeight.w500,
      letterSpacing: .1,
      color: muted,
    ),
  );
}

abstract final class FouLovTheme {
  static ThemeData get jour => _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: FouLovColors.rouge,
      onPrimary: Colors.white,
      primaryContainer: FouLovColors.rose,
      onPrimaryContainer: Color(0xFFB00D2E),
      secondary: FouLovColors.discret,
      onSecondary: Colors.white,
      secondaryContainer: FouLovColors.grisFonce,
      onSecondaryContainer: FouLovColors.encre,
      tertiary: Color(0xFFE59A1A),
      onTertiary: FouLovColors.encre,
      error: Color(0xFFD92D20),
      onError: Colors.white,
      errorContainer: Color(0xFFFDECEA),
      onErrorContainer: Color(0xFF8A1C12),
      surface: FouLovColors.blanc,
      onSurface: FouLovColors.encre,
      onSurfaceVariant: FouLovColors.discret,
      surfaceContainerLowest: FouLovColors.blanc,
      surfaceContainerLow: FouLovColors.blanc,
      surfaceContainer: FouLovColors.blanc,
      surfaceContainerHigh: FouLovColors.blanc,
      surfaceContainerHighest: FouLovColors.gris,
      outline: FouLovColors.ligne,
      outlineVariant: FouLovColors.ligne,
      inverseSurface: Color(0xFF1C1C1F),
      onInverseSurface: Colors.white,
      inversePrimary: Color(0xFFFF6B84),
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: Colors.transparent,
    ),
    Love.jour,
  );

  static ThemeData get nuit => _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: FouLovColors.rougeNuit,
      onPrimary: Colors.white,
      primaryContainer: FouLovColors.roseNuit,
      onPrimaryContainer: Color(0xFFFF8FA3),
      secondary: FouLovColors.discretNuit,
      onSecondary: FouLovColors.noir,
      secondaryContainer: FouLovColors.nuit3,
      onSecondaryContainer: FouLovColors.texteNuit,
      tertiary: Color(0xFFF2B54A),
      onTertiary: FouLovColors.noir,
      error: Color(0xFFFF6B5E),
      onError: FouLovColors.noir,
      errorContainer: Color(0xFF3A1210),
      onErrorContainer: Color(0xFFFFB4AB),
      surface: FouLovColors.noir,
      onSurface: FouLovColors.texteNuit,
      onSurfaceVariant: FouLovColors.discretNuit,
      surfaceContainerLowest: FouLovColors.noir,
      surfaceContainerLow: FouLovColors.nuit1,
      surfaceContainer: FouLovColors.nuit1,
      surfaceContainerHigh: FouLovColors.nuit2,
      surfaceContainerHighest: FouLovColors.nuit2,
      outline: FouLovColors.ligneNuit,
      outlineVariant: FouLovColors.ligneNuit,
      inverseSurface: FouLovColors.texteNuit,
      onInverseSurface: FouLovColors.noir,
      inversePrimary: FouLovColors.rouge,
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: Colors.transparent,
    ),
    Love.nuit,
  );

  static ThemeData _build(ColorScheme cs, Love love) {
    final night = cs.brightness == Brightness.dark;
    final text = FouLovText.theme(cs.onSurface, cs.onSurfaceVariant);
    final base = ThemeData(colorScheme: cs, useMaterial3: true, fontFamily: FouLovText.sans);
    const pill = StadiumBorder();
    final sheet = night ? FouLovColors.nuit1 : FouLovColors.blanc;
    return base.copyWith(
      extensions: [love],
      textTheme: text,
      primaryTextTheme: text,
      scaffoldBackgroundColor: cs.surface,
      canvasColor: cs.surface,
      dividerColor: cs.outline,
      splashFactory: InkSparkle.splashFactory,
      highlightColor: Colors.transparent,
      // Transitions du système : retour prédictif d'Android (on voit l'écran précédent pendant le geste).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      // Barre du haut à plat, du même blanc que l'écran ; une ombre très légère seulement quand on défile dessous.
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: night ? 0 : 2,
        shadowColor: Colors.black.withValues(alpha: .35),
        centerTitle: false,
        titleSpacing: 20,
        toolbarHeight: 60,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: cs.onSurface, size: 24),
        actionsIconTheme: IconThemeData(color: cs.onSurface, size: 24),
        systemOverlayStyle: (night ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        ),
      ),
      iconTheme: IconThemeData(color: cs.onSurface, size: 24),
      // Listes plates, bord à bord, comme les réglages d'Android ou de WhatsApp.
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        minVerticalPadding: 12,
        horizontalTitleGap: 18,
        minLeadingWidth: 24,
        iconColor: cs.onSurfaceVariant,
        textColor: cs.onSurface,
        titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        subtitleTextStyle: text.bodySmall,
        leadingAndTrailingTextStyle: text.bodySmall,
      ),
      dividerTheme: DividerThemeData(color: cs.outline, thickness: .6, space: .6),
      cardTheme: CardThemeData(
        color: love.surface2,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      // Filtres : gris quand ils sont éteints, noirs (blancs la nuit) quand ils sont choisis, comme Google Photos.
      chipTheme: ChipThemeData(
        shape: pill,
        side: BorderSide.none,
        backgroundColor: love.surface2,
        selectedColor: cs.onSurface,
        disabledColor: love.surface2,
        labelStyle: text.labelMedium?.copyWith(color: cs.onSurface),
        secondaryLabelStyle: text.labelMedium?.copyWith(color: cs.surface),
        checkmarkColor: cs.surface,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: love.surface2,
        hintStyle: text.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
        labelStyle: text.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
        floatingLabelStyle: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cs.onSurface, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cs.error, width: 1.2),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: cs.primary,
        selectionColor: cs.primary.withValues(alpha: .25),
        selectionHandleColor: cs.primary,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: sheet,
        modalBackgroundColor: sheet,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: cs.onSurfaceVariant.withValues(alpha: .35),
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: sheet,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: sheet,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: .25),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: text.bodyLarge,
        labelTextStyle: WidgetStatePropertyAll(text.bodyLarge),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(sheet),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: night ? FouLovColors.nuit3 : const Color(0xFF1C1C1F),
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
        actionTextColor: const Color(0xFFFF8FA3),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      // Barre d'onglets du système : pastille grise sous l'onglet ouvert, icône pleine.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: love.pressed,
        indicatorShape: pill,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelSmall?.copyWith(
            fontSize: 12,
            color: s.contains(WidgetState.selected) ? cs.onSurface : cs.onSurfaceVariant,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(size: 24, color: s.contains(WidgetState.selected) ? cs.onSurface : cs.onSurfaceVariant),
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: cs.primary,
        textColor: Colors.white,
        textStyle: const TextStyle(fontFamily: FouLovText.sans, fontSize: 11, fontWeight: FontWeight.w700),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        extendedTextStyle: text.labelLarge?.copyWith(color: Colors.white),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50), // pleine largeur seulement dans une colonne étirée (pas dans les dialogues)
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: pill,
          textStyle: text.labelLarge,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: pill,
          elevation: 0,
          backgroundColor: love.surface2,
          foregroundColor: cs.onSurface,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: pill,
          foregroundColor: cs.onSurface,
          side: BorderSide(color: night ? FouLovColors.nuit3 : const Color(0xFFD4D4DA)),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: cs.primary,
          minimumSize: const Size(64, 44), // hauteur confortable, largeur selon le contexte
          shape: pill,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: cs.onSurface)),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? cs.onSurface : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? cs.surface : cs.onSurface,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? cs.surface : cs.onSurfaceVariant,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: night ? FouLovColors.nuit3 : const Color(0xFFD4D4DA))),
          textStyle: WidgetStatePropertyAll(text.labelMedium?.copyWith(fontWeight: FontWeight.w600)),
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : (night ? FouLovColors.discretNuit : Colors.white),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cs.primary : (night ? FouLovColors.nuit3 : const Color(0xFFD9D9DF)),
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        thumbIcon: const WidgetStatePropertyAll(null),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? cs.primary : null),
        side: BorderSide(color: cs.onSurfaceVariant, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cs.primary : cs.onSurfaceVariant,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: cs.primary,
        linearTrackColor: love.pressed,
        circularTrackColor: Colors.transparent,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: cs.primary,
        inactiveTrackColor: love.pressed,
        thumbColor: cs.primary,
        overlayColor: cs.primary.withValues(alpha: .12),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: const Color(0xE61C1C1F), borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontFamily: FouLovText.sans, fontSize: 12.5, color: Colors.white),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: cs.onSurface,
        unselectedLabelColor: cs.onSurfaceVariant,
        indicatorColor: cs.primary,
        dividerColor: cs.outline,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: sheet,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: sheet,
        headerForegroundColor: cs.onSurface,
      ),
      timePickerTheme: TimePickerThemeData(backgroundColor: sheet),
    );
  }
}
