import 'package:flutter/material.dart';

/// `class AppTheme` only groups things together.
/// Everything inside is `static` → it belongs to the CLASS itself,
/// so we use it WITHOUT creating an object:  AppTheme.primaryColor
///
/// THE RULE OF THE PROJECT (design system v2):
///   Page files never write a colour, a font size, a corner radius or an
///   animation time by hand. They read them from HERE.
///   Want a new look? Add a token here first, then use it in the page.
///
/// WHY keep the old names (primaryColor, secondaryColor …)?
///   Dozens of pages already use them. If we keep the NAMES and only change
///   the VALUES, the whole app re-colours itself and nothing breaks.
class AppTheme {
  // -------------------------------------------------------------------
  // 1) COLOUR RAMPS (the raw ingredients, sampled from the ARAL logo)
  // A "ramp" = one colour in 7 shades, 50 = lightest … 900 = darkest.
  // Pages should NOT use these directly; they use the named roles in
  // section 2. The ramps exist so the roles can be defined from them.
  // `static const Color(0xFF0C7059)`: 0xFF = fully opaque, 0C7059 = hex.
  // -------------------------------------------------------------------

  // Green: 500 is the logo green.
  static const Color green50 = Color(0xFFE8F8F3);
  static const Color green100 = Color(0xFFC4EEE1);
  static const Color green300 = Color(0xFF6AD6B8);
  static const Color green500 = Color(0xFF18B890); // logo green
  static const Color green700 = Color(0xFF0C7059);
  static const Color green800 = Color(0xFF094F40);
  static const Color green900 = Color(0xFF06332A);

  // Graphite: 700 is the logo stripes.
  static const Color graphite50 = Color(0xFFF5F6F7);
  static const Color graphite100 = Color(0xFFE7E9EB);
  static const Color graphite300 = Color(0xFFB6BABF);
  static const Color graphite500 = Color(0xFF6B7076);
  static const Color graphite700 = Color(0xFF38383C); // logo stripes
  static const Color graphite800 = Color(0xFF26272A);
  static const Color graphite900 = Color(0xFF17181A);

  // -------------------------------------------------------------------
  // 2) COLOUR ROLES (what pages use)
  // Same names as before → only the values changed (navy/orange → green).
  //
  // CONTRAST RULE: white text on green500 is only 2.5 : 1 (too low).
  //   • green700 = buttons, selected tabs, green text   (white on it = 6 : 1)
  //   • green500 (accentColor) = fills, indicators, gradients ONLY
  // -------------------------------------------------------------------

  // --- Main (was navy) ---
  static const Color primaryColor = green700;
  static const Color primaryContainer = green100; // selected pill / tint
  static const Color onPrimaryContainer = green900; // text on that tint

  // --- Accent (was burnt orange) ---
  // secondaryColor is used in ~50 places for ICONS, TEXT, BORDERS and
  // SELECTED states. Those need to be READABLE, so for now it is green 700
  // (the same as primary). Nothing becomes pale or unreadable.
  // The pale logo green is available as `accentColor` below, and each page
  // round moves the decorative bits (indicators, progress, highlights) to it.
  static const Color secondaryColor = green700;
  static const Color accentColor =
      green500; // logo green: fills/indicators only
  static const Color secondaryContainer = green50; // soft tinted surfaces
  static const Color onSecondaryContainer = green800; // text on that tint

  // --- Backgrounds & text ---
  static const Color backgroundColor = graphite50;
  static const Color surfaceColor = Colors.white;
  static const Color textColorPrimary = graphite900;
  static const Color textColorSecondary = graphite500;
  static const Color borderColor = graphite100;

  // AURORA: the slightly stronger line of FIELDS, the search bar and
  // outlined chips. `borderColor` (very light) is for cards and dividers;
  // a text field needs a line the eye can find on the pale page.
  static const Color outlineColor = Color(0xFFD5D8DB);

  // --- Status colours (meaning, not decoration) ---
  // RULE (decided with the team, option A):
  //   • The bright logo green (accentColor) is BRAND: buttons, indicators.
  //   • successColor is a deep FOREST green: it is the only "good" green.
  //     It appears ONLY as: a "+" quantity, the border of an Active chip.
  //   • errorColor appears ONLY as: a "-" quantity, the border of an
  //     Inactive chip, and real errors (message border + icon).
  //   • Neither colour is ever used as a big filled area.
  // Because forest (hue 140, dark) and logo green (hue 166, bright) differ
  // in LIGHTNESS, they can't be confused. Numbers always carry a "+" / "-"
  // sign, so colour is never the only clue (colour-blind friendly).
  static const Color successColor = Color(0xFF1B8F43); // "+" numbers, Active
  static const Color errorColor = Color(0xFFBA1A1A); // "-" numbers, errors

  // Soft tints of the status colours (chips, icon bubbles, card accents).
  // AURORA: IN is green and OUT is red again (IN/OUT badges, hero number
  // box on the detail page, the IN/OUT switch). These two soft fills sit
  // behind the arrow badge and the selected IN / OUT segment.
  static const Color successContainer = Color(0xFFE3F6EA);
  static const Color errorContainer = Color(0xFFFDE8E8);

  // A SOFT red for big areas that must not shout: the "Out" bars of the
  // Dashboard chart (the "In" bars use the bright logo green, accentColor).
  static const Color errorSoft = Color(0xFFEE8E8E);

  // Grey for a DEACTIVATED worker or a disabled thing. Not for readable text.
  static const Color greyColor = graphite300;

  // YELLOW = "waiting / needs attention" (Pending staff, offline banner,
  // items waiting to sync).
  //   warningColor     → dark amber for TEXT and ICONS on yellow (readable)
  //   warningContainer → the pale yellow fill of a chip / banner
  //   warningBorder    → the stronger yellow outline (and badge fill)
  static const Color warningColor = Color(0xFF7A6000);
  static const Color warningContainer = Color(0xFFFFF6D6);
  static const Color warningBorder = Color(0xFFD9A800);

  // Text on the success tint (Import page chips / tiles).
  static const Color onSuccessContainer = Color(0xFF17642F);

  // -------------------------------------------------------------------
  // 3) GRADIENTS: ONE colour in different shades (no second hue)
  //
  // LinearGradient = a smooth blend between colours along a line.
  //   begin / end → the direction of that line.
  //   colors      → the colours, in order along the line.
  //   stops       → WHERE each colour sits (0.0 = start, 1.0 = end); needs
  //                 the same number of items as `colors`.
  //
  // WHERE gradients are allowed: splash, login header, drawer header, ONE
  // hero card per screen. NEVER behind lists, tables, forms or reports.
  // -------------------------------------------------------------------

  /// Dark green, top to bottom. White text/logo on it.
  /// (Splash, login header, drawer header.)
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [green900, green800, green700],
    stops: [0.0, 0.5, 1.0],
  );

  /// AURORA header: white at the top, pale mint at the bottom. DARK text on
  /// it. Used by the Log in / Sign up header (the wave is cut into it).
  static const LinearGradient auroraHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.white, Color(0xFFDDF5EB)],
  );

  /// Mid green, diagonal. White text on it.
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [green700, green500],
    stops: [0.0, 1.0],
  );

  /// Very light green. Put DARK text on it (onSecondaryContainer).
  static const LinearGradient tintGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [green50, green100],
    stops: [0.0, 1.0],
  );

  // OLD NAMES kept so existing pages still compile. They now point at the
  // new green gradients. Each page round will switch to the new names, then
  // these two lines can be deleted.
  static const LinearGradient sunriseGradient = brandGradient;
  static const LinearGradient peachGradient = tintGradient;

  // -------------------------------------------------------------------
  // 4) SHAPE: one radius scale (buttons and fields share the same one)
  //   sm 8  → fields, buttons, chips
  //   md 12 → cards, list rows, dialogs
  //   lg 20 → login sheet, bottom sheets (top corners)
  //   full  → status badges and avatars only
  // `Radius.circular(8)` = quarter-circle of radius 8 on a corner.
  // `BorderRadius.all(...)` = the same radius on all four corners.
  // -------------------------------------------------------------------
  static const double radiusSm = 16;
  static const double radiusMd = 24;
  static const double radiusLg = 28;
  static const double radiusFull = 999; // bigger than any box → pill shape

  static const BorderRadius borderRadiusSm = BorderRadius.all(
    Radius.circular(radiusSm),
  );
  static const BorderRadius borderRadiusMd = BorderRadius.all(
    Radius.circular(radiusMd),
  );
  static const BorderRadius borderRadiusLg = BorderRadius.all(
    Radius.circular(radiusLg),
  );
  static const BorderRadius borderRadiusFull = BorderRadius.all(
    Radius.circular(radiusFull),
  );

  // -------------------------------------------------------------------
  // 5) SPACING: multiples of 4. Use these in EdgeInsets / SizedBox.
  //   Example:  Padding(padding: EdgeInsets.all(AppTheme.spaceLg))
  // -------------------------------------------------------------------
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double space2xl = 32;

  // Height of buttons and text fields on phones (44 is the minimum touch
  // target, 48 is comfortable with gloves in the warehouse).
  static const double controlHeight = 48;

  // Icon sizes. `sm` sits inside chips, `md` is the normal icon,
  // `lg` is app-bar / navigation size.
  static const double iconSm = 16;
  static const double iconMd = 20;
  static const double iconLg = 24;

  // Diameter of the round IN / OUT badge (DirectionBadge widget).
  static const double badgeSm = 28; // dashboard "today" card
  static const double badgeMd = 44; // list rows
  static const double badgeLg = 64; // top of the Transaction detail page

  // Line thickness for outlines. Colour-on-border rules use these.
  static const double borderThin = 1; // cards, fields
  static const double borderMedium = 1.5; // chips, outlined buttons
  static const double borderThick = 2; // selected / error outline

  // -------------------------------------------------------------------
  // 6) MOTION: short, purposeful, never looping forever.
  // Duration = how long. Curve = how it speeds up / slows down.
  //   easeOutCubic → starts fast, ends gently (things APPEARING)
  //   easeInCubic  → starts gently, ends fast (things LEAVING)
  //   easeInOutCubic → gentle both ends (things MOVING)
  // Use with implicit widgets, e.g.
  //   AnimatedContainer(duration: AppTheme.durBase, curve: AppTheme.easeEnter)
  // When the phone has "reduce motion" on, pages should use Duration.zero
  // (check MediaQuery.of(context).disableAnimations).
  // -------------------------------------------------------------------
  static const Duration durFast = Duration(milliseconds: 120); // press, ripple
  static const Duration durBase = Duration(milliseconds: 200); // fades, chips
  static const Duration durMedium = Duration(
    milliseconds: 300,
  ); // pages, sheets
  static const Duration durSlow = Duration(
    milliseconds: 500,
  ); // splash, count-up
  // One full slow "breath" of a background (glow brightening and fading,
  // soft colour patches drifting). Used ONLY on the splash screen, and only
  // while it is visible. Turned off when the phone has "reduce motion" on.
  static const Duration durAmbient = Duration(seconds: 12);

  static const Curve easeEnter = Curves.easeOutCubic;
  static const Curve easeExit = Curves.easeInCubic;
  static const Curve easeMove = Curves.easeInOutCubic;

  // -------------------------------------------------------------------
  // 7) THE THEME
  // `static ThemeData get lightTheme` is a GETTER: it looks like a
  // variable (AppTheme.lightTheme) but runs this code and RETURNS a
  // ThemeData object. main.dart passes it to MaterialApp(theme: ...).
  // -------------------------------------------------------------------
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamilyFallback: const ['NotoSansArabic'],
      primaryColor: primaryColor,
      scaffoldBackgroundColor: backgroundColor, // every Scaffold's background
      // ColorScheme = the named colour ROLES Material widgets use
      // automatically (buttons use `primary`, chips use `secondaryContainer`…).
      // fromSeed builds a full matching palette from one colour, then we
      // OVERRIDE the roles we care about so they match the design exactly.
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        primary: primaryColor,
        onPrimary: Colors.white,
        primaryContainer: primaryContainer,
        onPrimaryContainer: onPrimaryContainer,
        secondary: secondaryColor,
        onSecondary: Colors.white,
        secondaryContainer: secondaryContainer,
        onSecondaryContainer: onSecondaryContainer,
        surface: surfaceColor,
        error: errorColor,
        // Material 3 normally tints surfaces with the seed colour when
        // content scrolls under them. Transparent = keep surfaces clean.
        surfaceTint: Colors.transparent,
      ),

      // --- AppBar (AURORA): the SAME pale colour as the page, no line ---
      // The bar melts into the page; only the title, the Online pill and
      // the round letter sit on it. Title on the LEFT, 20 semi-bold.
      appBarTheme: const AppBarTheme(
        backgroundColor: backgroundColor,
        foregroundColor: textColorPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textColorPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),

      // --- Cards: white with a thin border, no shadow (radius md = 12) ---
      cardTheme: CardThemeData(
        color: surfaceColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadiusMd,
          side: const BorderSide(color: borderColor, width: 1),
        ),
      ),

      // --- Main buttons: bright logo green + DARK text, radius sm, 48 high ---
      // White on bright green is only 2.5 : 1 (hard to read in sunlight);
      // graphite 900 on it is 7 : 1.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: textColorPrimary,
          elevation: 0,
          minimumSize: const Size(64, controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: borderRadiusSm),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: textColorPrimary,
          minimumSize: const Size(64, controlHeight),
          shape: RoundedRectangleBorder(borderRadius: borderRadiusSm),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      // Secondary button (e.g. Cancel): white, GREEN border, green text.
      // (AURORA: was a black outline; green fits the brighter look.)
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          minimumSize: const Size(64, controlHeight),
          side: const BorderSide(color: primaryColor, width: borderMedium),
          shape: RoundedRectangleBorder(borderRadius: borderRadiusSm),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      // Text button (e.g. "See all", "Reset"): green text (AURORA).
      // Text button (e.g. "See all", "Reset", "Done"): green text (AURORA).
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
          minimumSize: const Size(64, controlHeight),
          shape: RoundedRectangleBorder(borderRadius: borderRadiusSm),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),

      // --- Floating action button (e.g. Export Excel): soft green tint ---
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: secondaryContainer,
        foregroundColor: onSecondaryContainer,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: borderRadiusMd),
      ),

      // --- Chips (filters): selected = soft green tint ---
      chipTheme: ChipThemeData(
        selectedColor: secondaryContainer,
        checkmarkColor: onSecondaryContainer,
        side: const BorderSide(color: outlineColor),
        shape: RoundedRectangleBorder(borderRadius: borderRadiusSm),
      ),

      // --- Bottom bar (NavigationBar, Material 3) ---
      // The selected tab gets a soft mint PILL behind its icon and a bold
      // dark label. Unselected = grey. No green text (low contrast).
      // WidgetStateProperty.resolveWith = "give me a different value
      // depending on the widget's state" (here: selected or not).
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            color: selected ? textColorPrimary : textColorSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final bool selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: iconLg,
            color: selected ? textColorPrimary : textColorSecondary,
          );
        }),
      ),

      // --- Tabs (e.g. Staff: All / Pending / Active / Inactive) ---
      // A 3 px bright-green underline under the selected tab; dark label.
      tabBarTheme: const TabBarThemeData(
        labelColor: textColorPrimary,
        unselectedLabelColor: textColorSecondary,
        indicatorColor: accentColor,
        dividerColor: borderColor,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        unselectedLabelStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),

      // --- Loading spinners: green 700 ---
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: primaryColor,
      ),

      // --- Dialogs: white, radius md ---
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: borderRadiusMd),
      ),

      // --- Bottom sheets: white, radius lg on the TOP corners only ---
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),

      // --- Snackbars (toasts): dark graphite, floating, radius md ---
      // Errors are drawn by showAppSnackBar (white + red border).
      snackBarTheme: SnackBarThemeData(
        actionTextColor: accentColor,
        backgroundColor: graphite900,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: borderRadiusMd),
      ),

      // --- Dividers: the same thin border colour ---
      dividerTheme: const DividerThemeData(color: borderColor, thickness: 1),

      // --- Search bar (Transactions page): AURORA = white PILL ---
      // White fill, a thin grey line, fully rounded ends. The line turns
      // green (thicker) while typing. Styled here once, so the page file
      // needs no colours or shapes.
      // `WidgetStateProperty.resolveWith` = "give a different value depending
      // on the state of the widget" (here: focused or not).
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: const WidgetStatePropertyAll(surfaceColor),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? const BorderSide(color: primaryColor, width: borderMedium)
              : const BorderSide(color: outlineColor, width: borderThin),
        ),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: borderRadiusSm),
        ),
        constraints: const BoxConstraints(minHeight: controlHeight + 2),
        hintStyle: const WidgetStatePropertyAll(
          TextStyle(color: textColorSecondary, fontSize: 14),
        ),
      ),
      // --- Text fields: thin border, GREEN border when focused ---
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: borderRadiusSm,
          borderSide: const BorderSide(color: outlineColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: borderRadiusSm,
          borderSide: const BorderSide(color: outlineColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: borderRadiusSm,
          borderSide: const BorderSide(color: primaryColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: borderRadiusSm,
          borderSide: const BorderSide(color: errorColor, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: borderRadiusSm,
          borderSide: const BorderSide(color: errorColor, width: 2),
        ),
        labelStyle: const TextStyle(color: textColorSecondary),

        // Placeholder (the hint in an empty field) is GRAY, like the search
        // bar. Typed text stays dark, so the two never look the same.
        hintStyle: const TextStyle(color: textColorSecondary),
      ),

      // --- Text styles: six sizes cover every screen ---
      //   display 32 · headline 24 · title 18 · body 16 · label 14 · caption 12
      // displayMedium / displaySmall keep their old sizes (28 / 24) so the
      // pages that already use them do not move.
      // ThemeData MERGES this with Flutter's defaults, so styles we do not
      // list here still exist.
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: textColorPrimary,
        ),
        displayMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: textColorPrimary,
        ),
        displaySmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: textColorPrimary,
        ),
        // NEW: headline = page titles, title = card/section titles.
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: textColorPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textColorPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textColorPrimary,
        ),
        // NEW: label = buttons, chips, tabs.
        labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(fontSize: 16, color: textColorPrimary),
        bodyMedium: TextStyle(fontSize: 14, color: textColorSecondary),
        bodySmall: TextStyle(fontSize: 12, color: textColorSecondary),
      ),
    );
  }
}
