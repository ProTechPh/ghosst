import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_dialogs.dart';
import '../premium.dart';
import '../services/ad_service.dart';
import '../services/worker_backend.dart';
import '../services/consent_service.dart';
import '../services/distribution.dart';
import '../services/play_store.dart';
import '../social_shell.dart';
import '../theme.dart';
import 'my_apps_screen.dart';
import 'announcements_screen.dart';
import 'feedback_screen.dart';
import 'referral_sheet.dart';
import 'tutorials_screen.dart';
import 'wallet_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.onSignOut,
    required this.onAccountDeleted,
    required this.onOpenKeys,
  });

  /// Signs out of the session. The shell flips back to the landing page.
  final VoidCallback onSignOut;

  /// Returns the shell to its signed-out state after permanent deletion.
  final VoidCallback onAccountDeleted;

  /// Pops this route and activates a bottom-bar tab (e.g. My Purchases).
  final VoidCallback onOpenKeys;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  AppUser? _user;
  int _coins = 0;
  bool _pushNotifications = true;
  List<Claim> _claims = [];
  bool _loading = true;

  /// Set when the coin balance could not be read; [_coins] keeps the last
  /// known value instead of dropping to 0.
  String _coinsError = '';
  TikTokStatus _tiktok = const TikTokStatus(connected: false);

  @override
  void initState() {
    super.initState();
    _load();
    unawaited(_loadTikTok());
  }

  Future<void> _loadTikTok() async {
    try {
      final st = await Backend.tiktokStatus();
      if (mounted) setState(() => _tiktok = st);
    } catch (_) {}
  }

  Future<void> _handleTikTok() async {
    if (_tiktok.connected) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Disconnect TikTok?'),
          content: Text(
            'Connected as ${_tiktok.displayName}. Unlink this account?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.red),
              child: const Text('Disconnect'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      try {
        await Backend.tiktokDisconnect();
        if (mounted) {
          setState(() => _tiktok = const TikTokStatus(connected: false));
          showAppToast(context, 'TikTok disconnected');
        }
      } catch (e) {
        if (mounted) {
          showAppToast(context, 'Failed: $e', kind: AppDialogKind.error);
        }
      }
      return;
    }
    try {
      final url = await Backend.tiktokAuthUrl();
      if (url.isNotEmpty) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          'Could not start TikTok login: $e',
          kind: AppDialogKind.error,
        );
      }
    }
  }

  Future<void> _load() async {
    var coinsError = '';
    // Balance alongside the other fetches — serial await cost one
    // round-trip before the profile could paint.
    final coinsFuture = Backend.coins().then<int>((v) => v).catchError((
      Object e,
    ) {
      coinsError = '$e';
      return _coins;
    });
    final results = await Future.wait<Object?>([
      coinsFuture,
      Backend.currentUser().catchError((_) => null),
      Backend.myClaims().catchError((_) => <Claim>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _coins = results[0] as int;
      _user = results[1] as AppUser?;
      _coinsError = coinsError;
      _claims = results[2] as List<Claim>;
      _loading = false;
    });
  }

  int get _spent => _claims.fold(0, (sum, c) => sum + c.cost);

  String get _name {
    final n = _user?.name.trim() ?? '';
    if (n.isNotEmpty) return n;
    final e = _user?.email.trim() ?? '';
    if (e.isNotEmpty) return e.split('@').first;
    return 'Ghosst member';
  }

  String get _email => _user?.email ?? '';

  String get _initial {
    final n = _name.trim();
    return n.isEmpty ? 'G' : n[0].toUpperCase();
  }

  /// Distinct apps/files purchased — download claims grouped by product.
  int get _appsOwned =>
      _claims.where((c) => c.isDownload).map((c) => c.productId).toSet().length;

  Future<void> _signOut() async {
    Navigator.of(context).pop();
    widget.onSignOut();
  }

  /// Play shows its own full-screen flow when there is an update; otherwise
  /// say so instead of leaving the tap with no feedback.
  Future<void> _checkForUpdate() async {
    final started = await PlayStore.checkForUpdate();
    if (!mounted || started) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          Distribution.isPlay
              ? "You're on the latest version."
              : 'Updates come from the Play Store build.',
        ),
      ),
    );
  }

  Future<void> _privacyChoices() async {
    final required = await ConsentService.privacyOptionsRequired();
    if (!mounted) return;
    if (!required) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No additional ad privacy choices are required in your region.',
          ),
        ),
      );
      return;
    }
    final error = await ConsentService.showPrivacyOptions();
    if (error != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open privacy choices: ${error.message}'),
          ),
        );
      }
    } else {
      final permitted = await ConsentService.canRequestAds();
      if (permitted && !AdService.adsEnabled) {
        try {
          await AdService.instance.initialize();
          unawaited(AdService.instance.preload());
          unawaited(AdService.instance.preloadInterstitial());
        } catch (e) {
          debugPrint(
            '[Consent] Error initializing ads after consent update: $e',
          );
        }
      }
    }
  }

  Future<void> _openPrivacyPolicy() async {
    await launchUrl(
      Uri.parse('https://protechph.github.io/ghosst/'),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _deleteAccount() async {
    var confirmed = false;
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded, color: AppColors.red),
          title: const Text('Delete account permanently?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This permanently deletes your account, coin balance, ad-reward history, and purchase records. This cannot be undone.',
                style: TextStyle(color: AppColors.textDim, height: 1.45),
              ),
              const SizedBox(height: 16),
              const Text('Type DELETE to confirm.'),
              const SizedBox(height: 8),
              TextField(
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                onChanged: (value) =>
                    setDialogState(() => confirmed = value.trim() == 'DELETE'),
                decoration: const InputDecoration(hintText: 'DELETE'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: confirmed
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Delete permanently'),
            ),
          ],
        ),
      ),
    );
    if (approved != true || !mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      await Backend.deleteAccount();
      if (!mounted) return;
      Navigator.of(context).pop(); // progress
      Navigator.of(context).pop(); // profile
      widget.onAccountDeleted();
    } catch (error) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Account could not be deleted: $error')),
      );
    }
  }

  // ignore: unused_element
  void _openWallet() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const WalletScreen()));
  }

  Future<void> _openReferral() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReferralSheet(
        referralCode: _user?.referralCode ?? '',
        onClaim: Backend.claimReferral,
      ),
    );
  }

  void _openAnnouncements() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AnnouncementsScreen()),
    );
  }

  void _openTutorials() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const TutorialsScreen()));
  }

  void _openFeedback() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FeedbackScreen()));
  }

  void _openAppOwned() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const MyAppsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        appBar: SocialAppBar(title: 'Settings'),
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    final name = (_user?.name ?? '').trim().isNotEmpty
        ? _user!.name.trim()
        : 'Ghosst member';
    final email = _user?.email ?? '';
    final photo = _user?.photoUrl ?? '';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'G';

    final bg = Colors.black;
    final fg = AppColors.text;
    final border = AppColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Settings',
              style: TextStyle(
                color: fg,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            if (email.isNotEmpty)
              Text(
                email,
                style: const TextStyle(
                  color: AppColors.textDim,
                  fontSize: 11.5,
                  fontWeight: FontWeight.normal,
                ),
              ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: border),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.huge),
          children: [
            if (_coinsError.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: _coinsBanner(),
              ),
            // Account Card (Liquid Glass)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.11),
                    Colors.white.withValues(alpha: 0.035),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.text,
                    backgroundImage:
                        photo.isEmpty ? null : NetworkImage(photo),
                    child: photo.isEmpty
                        ? Text(
                            initial,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          email.isEmpty ? 'Ghosst Account' : '$email · ${groupDigits(_coins)} coins',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Push Notifications Toggle
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.lg,
                vertical: 10,
              ),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Push Notifications',
                          style: TextStyle(
                            color: AppColors.text,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Key restocks, coin credits & DMs',
                          style: TextStyle(
                            color: AppColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _pushNotifications,
                    activeThumbColor: Colors.white,
                    activeTrackColor: AppColors.primary,
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor: AppColors.surfaceHigh,
                    onChanged: (v) => setState(() => _pushNotifications = v),
                  ),
                ],
              ),
            ),

            // Edge-to-edge X-style Settings Rows
            _xSettingsRow(
              title: 'My Keys & Claims',
              subtitle: '${groupDigits(_claims.length)} claimed license keys & APKs',
              onTap: widget.onOpenKeys,
            ),
            _xSettingsRow(
              title: _tiktok.connected ? 'TikTok Connected' : 'Connect TikTok',
              subtitle: _tiktok.connected
                  ? '${_tiktok.displayName} · Tap to disconnect'
                  : 'Link your TikTok to share posts in Ghosst',
              onTap: () => unawaited(_handleTikTok()),
            ),
            if (Distribution.showsDownloadStore)
              _xSettingsRow(
                title: 'App Owned',
                subtitle: '${groupDigits(_appsOwned)} apps in your library',
                onTap: _openAppOwned,
              ),
            _xSettingsRow(
              title: 'Referral Program',
              subtitle: 'Share your link & earn +5 coins',
              onTap: _openReferral,
            ),
            _xSettingsRow(
              title: 'Announcements',
              subtitle: 'News and official updates',
              onTap: _openAnnouncements,
            ),
            _xSettingsRow(
              title: 'Tutorials & Help',
              subtitle: 'How to claim keys & install APKs',
              onTap: _openTutorials,
            ),
            _xSettingsRow(
              title: 'Send Feedback',
              subtitle: 'Report bugs or suggest features',
              onTap: _openFeedback,
            ),
            _xSettingsRow(
              title: 'Privacy Choices',
              subtitle: 'Manage ad consent preferences',
              onTap: _privacyChoices,
            ),
            _xSettingsRow(
              title: 'Privacy Policy',
              subtitle: 'Data handling & account deletion info',
              onTap: _openPrivacyPolicy,
            ),
            _xSettingsRow(
              title: 'Rate us on Play Store',
              subtitle: 'Support Ghosst with a review',
              onTap: PlayStore.rate,
            ),
            _xSettingsRow(
              title: 'Check for updates',
              subtitle: 'Check if a newer build is available',
              onTap: _checkForUpdate,
            ),

            const SizedBox(height: 8),
            // Danger Zone (Liquid Glass)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _signOut,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.09),
                            Colors.white.withValues(alpha: 0.03),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Text(
                        'Log out',
                        style: TextStyle(
                          color: fg,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _deleteAccount,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.red.withValues(alpha: 0.14),
                            AppColors.red.withValues(alpha: 0.04),
                          ],
                        ),
                        border: Border.all(
                          color: AppColors.red.withValues(alpha: 0.30),
                        ),
                      ),
                      child: const Text(
                        'Delete account',
                        style: TextStyle(
                          color: AppColors.red,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            Center(
              child: FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (context, snap) {
                  final info = snap.data;
                  return Text(
                    info == null
                        ? 'Ghosst'
                        : 'Ghosst v${info.version}+${info.buildNumber}',
                    style: const TextStyle(
                      color: AppColors.textDim,
                      fontSize: 11,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _xSettingsRow({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.085),
                    Colors.white.withValues(alpha: 0.028),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fg,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    CupertinoIcons.chevron_right,
                    size: 15,
                    color: AppColors.textDim,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _coinsBanner() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md - 2,
        AppSpace.sm,
        AppSpace.md - 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Coins may be out of date. $_coinsError',
              style: AppText.caption.copyWith(color: AppColors.red),
            ),
          ),
          TextButton(onPressed: _load, child: const Text('Retry')),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _header() {
    return Row(
      children: [
        Container(
          width: 72,
          height: 72,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            gradient: kNeonGradient,
            // Squircle, not a circle — it belongs to the same radius family
            // as the cards around it.
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.30),
                blurRadius: 30,
                spreadRadius: -8,
              ),
            ],
          ),
          child: Container(
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card - 2),
            ),
            child: (_user?.photoUrl != null && _user!.photoUrl!.isNotEmpty)
                ? Image.network(
                    _user!.photoUrl!,
                    fit: BoxFit.cover,
                    width: 72,
                    height: 72,
                    errorBuilder: (_, _, _) => Text(
                      _initial,
                      style: AppText.headline.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                : Text(
                    _initial,
                    style: AppText.headline.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: AppSpace.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.title.copyWith(fontSize: 22),
              ),
              if (_email.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xs),
                Text(
                  _email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ignore: unused_element
  Widget _stats() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.lg,
      ),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: Color(0x0FFFFFFF)),
          bottom: BorderSide(color: Color(0x0FFFFFFF)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: StatCell(
              label: 'Coins',
              value: groupDigits(_coins),
              icon: Icons.monetization_on_rounded,
              color: AppColors.gold,
            ),
          ),
          _statDivider(),
          Expanded(
            child: StatCell(
              label: 'Keys',
              value: groupDigits(_claims.length),
              icon: Icons.key_rounded,
              color: AppColors.primary,
            ),
          ),
          _statDivider(),
          Expanded(
            child: StatCell(
              label: 'Spent',
              value: groupDigits(_spent),
              icon: Icons.trending_down_rounded,
              color: AppColors.textDim,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statDivider() {
    return Container(
      width: 1,
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      color: Colors.white.withValues(alpha: 0.06),
    );
  }

  /// Grouped settings: one surface, hairline separators between rows.
  // ignore: unused_element
  Widget _group(List<Widget> rows) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) {
        children.add(
          const Divider(height: 1, thickness: 1, color: AppColors.border),
        );
      }
      children.add(rows[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  // ignore: unused_element
  Widget _row({
    required IconData icon,
    required String label,
    String? hint,
    required VoidCallback onTap,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: AppSpace.md + 2,
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.textDim),
              const SizedBox(width: AppSpace.md + 2),
              Expanded(
                child: Text(
                  label,
                  style: AppText.subtitle.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (hint != null) Text(hint, style: AppText.caption),
              const SizedBox(width: AppSpace.sm),
              Icon(
                CupertinoIcons.chevron_right,
                size: 14,
                color: AppColors.textDim.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _deleteBlock() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.red.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.30)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: _deleteAccount,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Row(
              children: [
                const Icon(
                  Icons.delete_forever_outlined,
                  size: 20,
                  color: AppColors.red,
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delete account',
                        style: AppText.subtitle.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.red,
                        ),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        'Permanently erases your coins, keys and history.',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_right,
                  size: 14,
                  color: AppColors.red.withValues(alpha: 0.7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
