import 'l10n/app_language.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';

import 'ui/portrait_viewport.dart';
import 'ui/game_ui.dart';
import 'ui/audio_feedback.dart';

import 'data/profile.dart';
import 'data/cloud_sync.dart';
import 'services/commerce_controller.dart';
import 'ui/developer_screen.dart';
import 'art/dot_screen.dart';
import 'art/raster_assets.dart';
import 'art/arcade_style.dart';
import 'art/toon_assets.dart';
import 'ui/game_theme.dart';

Future<void> main() async {
  DotBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Mulmaru',
    ], await rootBundle.loadString('assets/fonts/Mulmaru-OFL.txt'));
  });
  await AppLanguage.instance.load();
  await RasterAssets.load();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final profile = await Profile.load();
  await profile.restoreDeveloperSession();
  final online = CloudSync(profile);
  final commerce = CommerceController(profile, online);
  runApp(LanguageScope(child: ShootingstarApp(profile: profile)));
  await commerce.initialize();
  online.initialize();
}

const ink = ArcadeStyle.ink;
const panel = ArcadeStyle.panel;
// Retain the shared accent's public name for existing screens and save flows.
const cyan = ArcadeStyle.gold;
const muted = ArcadeStyle.muted;
// v13 sticker flat: dark-brown text on paper needs no text shadow.
const toonTextShadows = <Shadow>[];

class ShootingstarApp extends StatelessWidget {
  const ShootingstarApp({super.key, required this.profile});
  final Profile profile;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: AppLanguage.instance.locale,
      supportedLocales: const [Locale('ko'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      onGenerateTitle: (_) => tr('수호묘 특공대'),
      navigatorObservers: [AudioNavigationObserver()],
      builder: (context, child) => AnimatedBuilder(
        animation: profile,
        builder: (_, _) => GameAudioHost(
          profile: profile.developerSession ?? profile,
          child: PortraitViewport(
            child: DotScreen(
              child: ToonBackdrop(child: child ?? const SizedBox()),
            ),
          ),
        ),
      ),
      title: '수호묘 특공대',
      theme: ThemeData(
        visualDensity: VisualDensity.standard,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.transparent,
        colorScheme: const ColorScheme.dark(
          primary: GameColors.coral,
          onPrimary: GameColors.onAction,
          secondary: GameColors.sky,
          surface: panel,
          onSurface: GameColors.text,
          outline: GameColors.textDim,
        ),
        fontFamily: 'Mulmaru',
        iconTheme: const IconThemeData(size: 28, color: GameColors.text),
        // v13: input fields are paper stickers with the bold brown line
        inputDecorationTheme: InputDecorationTheme(
          floatingLabelAlignment: FloatingLabelAlignment.center,
          filled: true,
          fillColor: GameColors.ink,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: GameColors.outline,
              width: GameSticker.line,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: GameColors.outline,
              width: GameSticker.line,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: GameColors.coral, width: 3),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: GameColors.danger, width: 3),
          ),
          labelStyle: const TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.textSoft,
            fontWeight: FontWeight.w800,
          ),
          floatingLabelStyle: const TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontWeight: FontWeight.w900,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: GameColors.text,
            textStyle: const TextStyle(
              fontFamily: 'Mulmaru',
              fontSize: GameType.compact,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        actionIconTheme: ActionIconThemeData(
          backButtonIconBuilder: (_) => const RasterIcon(Icons.arrow_back),
          closeButtonIconBuilder: (_) => const RasterIcon(Icons.close),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: GameColors.text,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontSize: GameType.subheading,
            fontWeight: FontWeight.w900,
          ),
        ),
        // v13: toasts are small paper stickers
        snackBarTheme: SnackBarThemeData(
          backgroundColor: GameColors.ink,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(
              color: GameColors.outline,
              width: GameSticker.line,
            ),
          ),
          contentTextStyle: const TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontSize: GameType.body,
            fontWeight: FontWeight.w800,
          ),
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: GameColors.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(
              color: GameColors.outline,
              width: GameSticker.line,
            ),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontSize: GameType.body,
            fontWeight: FontWeight.w900,
          ),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: GameColors.panel,
          indicatorColor: GameColors.butter,
          surfaceTintColor: Colors.transparent,
        ),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontWeight: FontWeight.w900,
          ),
          titleLarge: TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontWeight: FontWeight.w900,
          ),
          titleMedium: TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontWeight: FontWeight.w800,
          ),
          bodyLarge: TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            height: GameType.line,
          ),
          bodyMedium: TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontSize: GameUi.body,
            height: GameType.line,
          ),
          bodySmall: TextStyle(
            fontFamily: 'Mulmaru',
            fontSize: GameUi.caption,
            color: GameColors.textSoft,
            height: GameType.line,
          ),
          labelLarge: TextStyle(
            fontFamily: 'Mulmaru',
            fontWeight: FontWeight.w800,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style:
              FilledButton.styleFrom(
                foregroundColor: GameColors.onAction,
                backgroundColor: GameColors.coral,
                disabledForegroundColor: GameColors.textDim,
                disabledBackgroundColor: GameColors.steel,
                minimumSize: const Size(48, GameUi.buttonHeight),
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                side: BorderSide.none,
                textStyle: const TextStyle(
                  fontFamily: 'Mulmaru',
                  fontWeight: FontWeight.w900,
                  fontSize: GameUi.buttonLabel,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ).copyWith(
                backgroundBuilder: (context, states, child) =>
                    _generatedButton(states, child, 2),
              ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style:
              OutlinedButton.styleFrom(
                foregroundColor: GameColors.text,
                backgroundColor: GameColors.ink,
                disabledForegroundColor: GameColors.textDim,
                disabledBackgroundColor: GameColors.steel,
                minimumSize: const Size(48, GameUi.buttonHeight),
                textStyle: const TextStyle(
                  fontFamily: 'Mulmaru',
                  fontSize: GameUi.buttonLabel,
                  fontWeight: FontWeight.w900,
                ),
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ).copyWith(
                backgroundBuilder: (context, states, child) =>
                    _generatedButton(states, child, 3),
              ),
        ),
        sliderTheme: SliderThemeData(
          trackHeight: 8,
          thumbShape: const RasterSliderThumb(),
          trackShape: const RasterSliderTrack(),
          overlayShape: SliderComponentShape.noOverlay,
          showValueIndicator: ShowValueIndicator.onDrag,
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: GameColors.text,
            disabledForegroundColor: GameColors.textDim,
          ),
        ),
        dividerTheme: const DividerThemeData(color: GameColors.steel),
        chipTheme: ChipThemeData(
          backgroundColor: GameColors.ink,
          selectedColor: GameColors.butter,
          side: const BorderSide(color: ArcadeStyle.outline, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(GameRadius.pill),
          ),
          labelStyle: const TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontWeight: FontWeight.w800,
          ),
          secondaryLabelStyle: const TextStyle(
            fontFamily: 'Mulmaru',
            color: GameColors.text,
            fontWeight: FontWeight.w900,
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: panel,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: const TextStyle(
            fontFamily: 'Mulmaru',
            fontSize: GameType.subheading,
            fontWeight: FontWeight.w900,
            color: GameColors.text,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(
              color: GameColors.outline,
              width: GameSticker.line,
            ),
          ),
        ),
      ),
      home: DeveloperSessionHost(profile: profile),
    );
  }
}

Widget _generatedButton(Set<WidgetState> states, Widget? child, int skin) =>
    Opacity(
      opacity: states.contains(WidgetState.disabled) ? .58 : 1,
      child: RasterPanel(
        skin: states.contains(WidgetState.disabled) ? 4 : skin,
        child: child ?? const SizedBox(),
      ),
    );
