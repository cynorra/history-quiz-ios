import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

const _bannerId = 'ca-app-pub-4674211063760769/6243381544';
const _interstitialId = 'ca-app-pub-4674211063760769/7663953627';
const _rewardedId = 'ca-app-pub-4674211063760769/9935214545';

/// AdMob banner, interstitial after a quiz and rewarded hint.
class Ads {
  static final ready = ValueNotifier(false);
  static bool privacyOptionsRequired = false;
  static InterstitialAd? _interstitial;
  static RewardedAd? _rewarded;

  /// Asks for consent where required, then starts the SDK.
  static Future<void> initialize() async {
    try {
      final done = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () async {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
          done.complete();
        },
        (_) => done.complete(),
      );
      await done.future;
      privacyOptionsRequired = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
      await MobileAds.instance.initialize();
      ready.value = true;
      _loadInterstitial();
      _loadRewarded();
    } catch (e) {
      debugPrint('Ads unavailable: $e');
    }
  }

  static void showPrivacyOptions() => ConsentForm.showPrivacyOptionsForm((_) {});

  static void _loadInterstitial() => InterstitialAd.load(
      adUnitId: _interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) => _interstitial = ad, onAdFailedToLoad: (_) => _interstitial = null));

  static void _loadRewarded() => RewardedAd.load(
      adUnitId: _rewardedId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) => _rewarded = ad, onAdFailedToLoad: (_) => _rewarded = null));

  static void showInterstitial() {
    final ad = _interstitial;
    _interstitial = null;
    if (ad == null) {
      if (ready.value) _loadInterstitial();
      return;
    }
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }

  /// Runs [onReward] after a rewarded ad, or at once when none is available.
  /// The future completes when the ad is gone, so the caller can pause its timer.
  static Future<void> showRewarded(VoidCallback onReward) {
    final ad = _rewarded;
    _rewarded = null;
    if (ad == null) {
      if (ready.value) _loadRewarded();
      onReward();
      return Future.value();
    }
    final closed = Completer<void>();
    void finish(RewardedAd a) {
      a.dispose();
      _loadRewarded();
      if (!closed.isCompleted) closed.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: finish,
      onAdFailedToShowFullScreenContent: (a, _) => finish(a),
    );
    ad.show(onUserEarnedReward: (_, _) => onReward());
    return closed.future;
  }
}

class BannerSlot extends StatefulWidget {
  const BannerSlot({super.key});
  @override
  State<BannerSlot> createState() => _BannerSlotState();
}

class _BannerSlotState extends State<BannerSlot> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    Ads.ready.addListener(_load);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _load() {
    if (!mounted || !Ads.ready.value || _ad != null) return;
    _ad = BannerAd(
      adUnitId: _bannerId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
    )..load();
  }

  @override
  void dispose() {
    Ads.ready.removeListener(_load);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _loaded
      ? Center(child: SizedBox(width: 320, height: 50, child: AdWidget(ad: _ad!)))
      : const SizedBox.shrink();
}
