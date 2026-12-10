import 'dart:async';

import 'package:flutter/material.dart';

import '../premium.dart';
import '../theme.dart';

/// Launch notice: the app and the injector/loader are separate products, and
/// Play ratings must reflect this app only. The close button only unlocks
/// after a 20s read window; skipping hides the notice for 24 hours (persisted
/// by the caller).
///
/// Bilingual on purpose: Tagalog ang default (audience), English ang toggle.
class NoticeScreen extends StatefulWidget {
  const NoticeScreen({super.key, required this.onSkip});

  final VoidCallback onSkip;

  @override
  State<NoticeScreen> createState() => _NoticeScreenState();
}

enum _Lang { tl, en }

/// One language's copy. Kept as data so both versions stay in step.
class _Copy {
  const _Copy({
    required this.title,
    required this.paragraphs,
    required this.contactLead,
    required this.contact,
    required this.thanks,
  });

  final String title;
  final List<String> paragraphs;
  final String contactLead;
  final String contact;
  final String thanks;
}

const _tl = _Copy(
  title: 'Paalala bago\nmagpatuloy.',
  paragraphs: [
    'Ang app na ito at ang injector ay magkaibang application at magkahiwalay '
        'silang gumagana.',
    'Ang pangunahing purpose ng app na ito ay para makapag-generate kayo ng '
        'keys. Hindi ito ang mismong injector at wala itong kontrol sa kung '
        'paano gumagana ang loader o injector.',
    'Kung makaranas kayo ng anumang problema, tulad ng bug, error, crash, o '
        'ibang issue habang ginagamit ang loader o injector, tandaan na '
        'hiwalay ang mga ito sa app na ito.',
    'Kung magbibigay kayo ng rating o review sa Play Store, sana ay ibase '
        'ninyo ito sa mismong experience ninyo sa paggamit ng GHOSST app, '
        'tulad ng key generation, login, at iba pang features nito. Huwag '
        'sanang ibase ang rating sa mga problema ng separate loader o injector '
        'dahil magkaiba ang kanilang functions.',
  ],
  contactLead: 'Kung may makita kayong bug o error sa mismong GHOSST app, '
      'maaari kayong direktang makipag-ugnayan sa developer sa Telegram:',
  contact: '@SylvieOfficeal',
  thanks: 'Salamat sa paggamit ng GHOSST at sa patuloy ninyong suporta!',
);

const _en = _Copy(
  title: 'Please read\nbefore continuing.',
  paragraphs: [
    'This app and the injector are two different applications and they work '
        'separately.',
    'The main purpose of this app is to let you generate keys. It is not the '
        'injector itself and it has no control over how the loader or injector '
        'works.',
    'If you run into any problem - a bug, an error, a crash, or any other '
        'issue - while using the loader or injector, remember that those are '
        'separate from this app.',
    'If you leave a rating or review on the Play Store, please base it on your '
        'own experience with the GHOSST app itself: key generation, login, and '
        "its other features. Please don't base your rating on problems from "
        'the separate loader or injector, because their functions are '
        'different.',
  ],
  contactLead: 'If you find a bug or error in the GHOSST app itself, you can '
      'contact the developer directly on Telegram:',
  contact: '@SylvieOfficeal',
  thanks: 'Thank you for using GHOSST and for your continued support!',
);

class _NoticeScreenState extends State<NoticeScreen> {
  static const int _readSeconds = 20;

  int _left = _readSeconds;
  Timer? _timer;
  _Lang _lang = _Lang.tl;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = _lang == _Lang.tl ? _tl : _en;
    final body = AppText.body.copyWith(
      color: AppColors.textDim,
      height: 1.6,
    );

    return PopScope(
      canPop: false,
      child: Material(
        color: Colors.black,
        child: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -1.0),
              radius: 1.15,
              colors: [Color(0x241D9BF0), Colors.black],
              stops: [0.0, 0.55],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                  child: Row(
                    children: [
                      const LogoBadge(size: 32),
                      const SizedBox(width: 10),
                      const Text(
                        'GHOSST',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.8,
                        ),
                      ),
                      const Spacer(),
                      _LangToggle(
                        lang: _lang,
                        onChanged: (l) => setState(() => _lang = l),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 1, color: AppColors.border),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              _lang == _Lang.tl
                                  ? 'MAHALAGANG PAALALA'
                                  : 'IMPORTANT NOTICE',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          copy.title,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            height: 1.15,
                            letterSpacing: -0.6,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < copy.paragraphs.length; i++) ...[
                                Text(copy.paragraphs[i], style: body),
                                if (i < copy.paragraphs.length - 1)
                                  const SizedBox(height: 12),
                              ],
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Divider(
                                  height: 1,
                                  color: AppColors.border,
                                ),
                              ),
                              Text(copy.contactLead, style: body),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.send_rounded,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      copy.contact,
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                copy.thanks,
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Bottom Sticky Dock
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: _left > 0
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              child: LinearProgressIndicator(
                                value: _left / _readSeconds,
                                minHeight: 4,
                                backgroundColor: AppColors.surfaceHigh,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Close unlocks in ${_left}s',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.textDim,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: FilledButton(
                            onPressed: widget.onSkip,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                            ),
                            child: const Text(
                              'Skip for 24 hours',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tagalog / English switch. Both notices must stay readable, so the reader
/// picks the one they understand.
class _LangToggle extends StatelessWidget {
  const _LangToggle({required this.lang, required this.onChanged});

  final _Lang lang;
  final ValueChanged<_Lang> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Segment(
            label: 'TL',
            selected: lang == _Lang.tl,
            onTap: () => onChanged(_Lang.tl),
          ),
          _Segment(
            label: 'EN',
            selected: lang == _Lang.en,
            onTap: () => onChanged(_Lang.en),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label == 'TL' ? 'Tagalog' : 'English',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: kMotionStandard,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md,
            vertical: AppSpace.sm,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: AppText.caption.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: selected ? AppColors.cyan : AppColors.textDim,
            ),
          ),
        ),
      ),
    );
  }
}
