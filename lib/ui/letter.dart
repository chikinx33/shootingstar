import 'package:flutter/material.dart';

import '../data/profile.dart';
import '../l10n/app_language.dart';
import '../services/ops.dart';
import '../services/update_service.dart';
import 'components.dart';
import 'game_theme.dart';
import 'info_dialog.dart';

const supportMail = 'raviok0623@gmail.com';

/// A letter to whoever makes the game (settings). It goes through our own
/// server; an answer needs a mail address, which the privacy window has.
Future<void> showLetter(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _Letter());

class _Letter extends StatefulWidget {
  const _Letter();
  @override
  State<_Letter> createState() => _LetterState();
}

class _LetterState extends State<_Letter> {
  final words = TextEditingController();
  bool sending = false, sent = false;
  String? note;

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (words.text.trim().runes.length < 3) {
      setState(() => note = '조금만 더 써 달라냥!');
      return;
    }
    setState(() {
      sending = true;
      note = null;
    });
    final wrong = await Ops.instance.letter(words.text, screen: 'settings');
    if (!mounted) return;
    setState(() {
      sending = false;
      sent = wrong == null;
      note = wrong;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return GameDialog(
      title: '편지',
      actions: [
        GameActionButton(
          key: const Key('letter-send'),
          label: sent
              ? '확인'
              : sending
              ? '부치는 중…'
              : '부치기',
          primary: true,
          onPressed: sending
              ? null
              : sent
              ? () => Navigator.pop(context)
              : _send,
        ),
      ],
      child: sent
          ? Text(tr('편지 잘 받았다냥! 꼭 읽어 보겠다냥.'), textAlign: TextAlign.center)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('letter-words'),
                  controller: words,
                  enabled: !sending,
                  minLines: 4,
                  maxLines: 4,
                  maxLength: 1000,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: GameColors.text),
                  decoration: InputDecoration(
                    hintText: tr('불편한 점, 바라는 점을 들려 달라냥!'),
                    counterText: '',
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr(note!),
                    style: const TextStyle(color: GameColors.danger),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
    );
  }
}

/// The policy, the ad choices where the law asks for them, and an address.
Future<void> showPrivacy(BuildContext context, Profile profile) {
  final store = profile.commerce;
  return showInfoDialog(
    context,
    title: '개인정보',
    actions: (_) => [
      GameActionButton(
        key: const Key('privacy-policy'),
        label: '처리방침 보기',
        primary: true,
        onPressed: () => UpdateService.open(UpdateService.privacyUrl),
      ),
      if (store != null && store.privacyRequired)
        GameActionButton(label: '광고 개인정보 선택', onPressed: store.showPrivacy),
      GameActionButton(
        label: '메일 보내기',
        onPressed: () => UpdateService.open('mailto:$supportMail'),
      ),
    ],
    children: const [Text(supportMail, textAlign: TextAlign.center)],
  );
}
