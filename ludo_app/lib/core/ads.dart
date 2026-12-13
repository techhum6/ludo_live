import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'settings.dart';

/// ---------------------------------------------------------------------------
/// AdMob ad unit IDs.
///
/// Paste your own IDs from the AdMob console here (Apps → Ad units). While they
/// are empty the app uses Google's test ads, which are safe to tap. Never tap
/// your own real ads: AdMob bans accounts for that.
///
/// The App ID (ca-app-pub-…~…) goes in android/app/build.gradle.kts
/// (admobAppId), not here.
/// ---------------------------------------------------------------------------
const String kBannerId = 'ca-app-pub-6341221648619202/5848987692';
const String kInterstitialId = 'ca-app-pub-6341221648619202/2921627369';
const String kAppOpenId = 'ca-app-pub-6341221648619202/1608545694';

// Google's official test units (Android).
const _testBanner = 'ca-app-pub-3940256099942544/9214589741';
const _testInterstitial = 'ca-app-pub-3940256099942544/1033173712';
const _testAppOpen = 'ca-app-pub-3940256099942544/9257395921';

/// All ads in one place, with rules that keep players happy:
/// * never during a game or a video call;
/// * a full-screen ad only after a finished game, at most once every 2 minutes;
/// * an app-open ad only when coming back after 30 s+ away, at most once every
///   4 hours, and only on the home screens;
/// * one small banner at the bottom of the home and online screens.
class Ads {
  Ads._();

  static bool _ready = false;
  static bool get ready => _ready;

  /// Set by game and room screens: no full-screen ads while true.
  static int _inGame = 0;
  static void enterGame() => _inGame++;
  static void leaveGame() => _inGame = (_inGame - 1).clamp(0, 1 << 30);

  static String get bannerId => _pick(kBannerId, _testBanner);
  static String get _interstitialId => _pick(kInterstitialId, _testInterstitial);
  static String get _appOpenId => _pick(kAppOpenId, _testAppOpen);

  // Real IDs only in release builds, so testing on your own phone never shows real ads.
  static String _pick(String real, String test) => (kReleaseMode && real.isNotEmpty) ? real : test;

  static InterstitialAd? _interstitial;
  static AppOpenAd? _appOpen;
  static DateTime? _appOpenLoadedAt;
  static bool _loadingInterstitial = false, _loadingAppOpen = false;
  static bool _fullScreenShowing = false;
  static DateTime _lastFullScreen = DateTime.fromMillisecondsSinceEpoch(0);
  static DateTime _lastAppOpen = DateTime.fromMillisecondsSinceEpoch(0);
  static DateTime? _pausedAt;
  static int _failures = 0;

  static const _interstitialGap = Duration(minutes: 2);
  static const _appOpenGap = Duration(hours: 4);
  static const _awayBeforeAppOpen = Duration(seconds: 30);

  /// Asks for consent where the law needs it (EU/UK), then starts the SDK.
  /// Safe to call without awaiting; ads simply start once it finishes.
  static Future<void> init() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await _gatherConsent();
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg));
      _ready = true;
      _readyNotifier.value = true;
      _loadInterstitial();
      _loadAppOpen();
    } catch (e) {
      debugPrint('Ads init failed: $e');
    }
  }

  static final ValueNotifier<bool> _readyNotifier = ValueNotifier(false);
  static ValueListenable<bool> get readyListenable => _readyNotifier;

  static Future<void> _gatherConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
        if (!done.isCompleted) done.complete();
      },
      (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future.timeout(const Duration(seconds: 15), onTimeout: () {});
  }

  /// True when the player must be offered a "Privacy options" button (EU/UK).
  static Future<bool> privacyOptionsRequired() async {
    try {
      return await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() == PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  static Future<void> showPrivacyOptions() => ConsentForm.showPrivacyOptionsForm((_) {});

  /* ---------------- interstitial: after a finished game ---------------- */

  static void _loadInterstitial() {
    if (!_ready || _interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: _interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingInterstitial = false;
          _failures = 0;
          _interstitial = ad;
        },
        onAdFailedToLoad: (err) {
          _loadingInterstitial = false;
          _retry(_loadInterstitial);
        },
      ),
    );
  }

  /// Call when a game has finished and the player is leaving the results.
  /// Shows a full-screen ad if one is ready and the last one wasn't too recent.
  static Future<void> afterGame() async {
    final ad = _interstitial;
    if (ad == null) return _loadInterstitial();
    if (_fullScreenShowing || DateTime.now().difference(_lastFullScreen) < _interstitialGap) return;
    _interstitial = null;
    final closed = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _onFullScreenStart(),
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _onFullScreenEnd();
        _loadInterstitial();
        if (!closed.isCompleted) closed.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _onFullScreenEnd();
        _loadInterstitial();
        if (!closed.isCompleted) closed.complete();
      },
    );
    await ad.show();
    await closed.future.timeout(const Duration(minutes: 2), onTimeout: () {});
  }

  /* ---------------- app open: coming back to the app ---------------- */

  static void _loadAppOpen() {
    if (!_ready || _appOpen != null || _loadingAppOpen) return;
    _loadingAppOpen = true;
    AppOpenAd.load(
      adUnitId: _appOpenId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingAppOpen = false;
          _appOpen = ad;
          _appOpenLoadedAt = DateTime.now();
        },
        onAdFailedToLoad: (_) {
          _loadingAppOpen = false;
          _retry(_loadAppOpen);
        },
      ),
    );
  }

  /// Wire to the app's lifecycle: shows an app-open ad on return when allowed.
  static void onLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Leaving to show our own full-screen ad doesn't count as going away.
      if (!_fullScreenShowing) _pausedAt = DateTime.now();
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    final away = _pausedAt == null ? Duration.zero : DateTime.now().difference(_pausedAt!);
    _pausedAt = null;
    if (away < _awayBeforeAppOpen || _inGame > 0 || _fullScreenShowing) return;
    if (DateTime.now().difference(_lastAppOpen) < _appOpenGap) return;
    if (DateTime.now().difference(_lastFullScreen) < _interstitialGap) return;
    final ad = _appOpen;
    // App-open ads expire after 4 hours.
    if (ad == null || DateTime.now().difference(_appOpenLoadedAt!) > const Duration(hours: 4)) {
      ad?.dispose();
      _appOpen = null;
      return _loadAppOpen();
    }
    _appOpen = null;
    _lastAppOpen = DateTime.now();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _onFullScreenStart(),
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _onFullScreenEnd();
        _loadAppOpen();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _onFullScreenEnd();
        _loadAppOpen();
      },
    );
    ad.show();
  }

  /* ---------------- shared ---------------- */

  static void _onFullScreenStart() {
    _fullScreenShowing = true;
    Sfx.suppressMusic(true);
  }

  static void _onFullScreenEnd() {
    _fullScreenShowing = false;
    _lastFullScreen = DateTime.now();
    Sfx.suppressMusic(false);
  }

  // Back off on failures (no fill, no internet): 10 s, 20 s, 40 s … up to 5 min.
  static void _retry(void Function() load) {
    _failures++;
    final secs = (10 * (1 << (_failures - 1).clamp(0, 5))).clamp(10, 300);
    Timer(Duration(seconds: secs), load);
  }
}

/// Adaptive banner that fills the screen width. Takes no space until an ad loads.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key});

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  int? _width;

  @override
  void initState() {
    super.initState();
    Ads.readyListenable.addListener(_maybeLoad);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = MediaQuery.sizeOf(context).width.truncate();
    if (w != _width) {
      _width = w;
      _maybeLoad();
    }
  }

  Future<void> _maybeLoad() async {
    if (!Ads.ready || _width == null || _ad != null) return;
    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(_width!);
    if (size == null || !mounted || _ad != null) return;
    _ad = BannerAd(
      adUnitId: Ads.bannerId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _ad = null;
          if (mounted) setState(() => _loaded = false);
          // Try again a bit later.
          Timer(const Duration(seconds: 45), () {
            if (mounted) _maybeLoad();
          });
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    Ads.readyListenable.removeListener(_maybeLoad);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
