"""Keep the v12.21 visual system from drifting (user 2026-12-11).

Run: python tools/qa/check_ui_tokens.py          (check)
     python tools/qa/check_ui_tokens.py --update (after a deliberate cleanup)

Rules for lib/ui and lib/main.dart:
- fontSize takes a GameType token (or a computed value), never a number.
- Raw `Color(0x...)` literals may only shrink: each file has a ceiling in
  tools/qa/ui_token_baseline.json (art tints that no token fits). New code
  uses GameColors (lib/ui/game_theme.dart).
- Raw Material buttons and dialogs (FilledButton, TextButton, AlertDialog,
  ...) may only shrink the same way; use GameActionButton / GameDialog.
- Every lobby tab except 동네 starts with the LobbyPageHeader template.
"""
from pathlib import Path
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
BASELINE = ROOT / 'tools/qa/ui_token_baseline.json'
KIT = {'game_theme.dart', 'game_ui.dart', 'game_decor.dart', 'ui_kit.dart'}
RAW_COLOR = re.compile(r'(?<![\w.])Color\(0x[0-9A-Fa-f]{8}\)')
RAW_WIDGET = re.compile(
    r'\b(?:FilledButton|TextButton|ElevatedButton|OutlinedButton|AlertDialog|'
    r'SimpleDialog|Dialog)(?:\.\w+)?\(')


def strip_comments(source):
    return re.sub(r'//[^\n]*|/\*[\s\S]*?\*/', '', source)


files = sorted((ROOT / 'lib/ui').rglob('*.dart')) + [ROOT / 'lib/main.dart']
errors = []
counts = {}
for path in files:
    rel = path.relative_to(ROOT).as_posix()
    source = strip_comments(path.read_text(encoding='utf-8'))
    for match in re.finditer(r'fontSize:\s*\d', source):
        line = source.count('\n', 0, match.start()) + 1
        errors.append(f'{rel}:{line}: fontSize must use a GameType token')
    if path.name in KIT:
        continue
    counts[rel] = {
        'colors': len(RAW_COLOR.findall(source)),
        'materialWidgets': len(RAW_WIDGET.findall(source)),
    }

lobby = {
    'lib/ui/catalog_screens.dart': "LobbyPageHeader(title: '고양이 상점'",
    'lib/ui/content_hub.dart': "LobbyPageHeader(title: '격납고'",
    'lib/ui/fleet_activity_screen.dart': "LobbyPageHeader(title: '임무'",
    'lib/ui/survival_meta.dart': 'LobbyPageHeader(',
    'lib/ui/module_workshop.dart': 'LobbyPage(',
}
for rel, needle in lobby.items():
    if needle not in (ROOT / rel).read_text(encoding='utf-8'):
        errors.append(f'{rel}: lobby tab must keep the LobbyPage header template')

if '--update' in sys.argv:
    BASELINE.write_text(json.dumps(counts, indent=1, sort_keys=True) + '\n',
                        encoding='utf-8', newline='\n')
    print(f'baseline updated: {sum(c["colors"] for c in counts.values())} colours, '
          f'{sum(c["materialWidgets"] for c in counts.values())} material widgets')
    sys.exit(0)

baseline = json.loads(BASELINE.read_text(encoding='utf-8'))
for rel, now in counts.items():
    ceiling = baseline.get(rel, {'colors': 0, 'materialWidgets': 0})
    if now['colors'] > ceiling['colors']:
        errors.append(f'{rel}: {now["colors"]} raw Color(0x..) literals (ceiling '
                      f'{ceiling["colors"]}); use GameColors tokens')
    if now['materialWidgets'] > ceiling['materialWidgets']:
        errors.append(f'{rel}: {now["materialWidgets"]} raw Material buttons/dialogs '
                      f'(ceiling {ceiling["materialWidgets"]}); use GameActionButton/GameDialog')

if errors:
    print('\n'.join(errors))
    sys.exit(1)
print(f'UI tokens passed: {len(files)} files; type scale, colour and widget ceilings, lobby template.')
