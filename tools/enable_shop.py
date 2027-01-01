"""Switch the paid shop on, one stage at a time. Without --commit it only shows.

    python tools/enable_shop.py                  # where every piece stands
    python tools/enable_shop.py key --commit     # the server may check Google receipts
    python tools/enable_shop.py sell --commit    # Google Play starts selling the five goods
    python tools/enable_shop.py stop --commit    # the server stops: the shop hides its goods

`key` makes a Google account that belongs to this game's server only
(purrtectors-shop@raviok-games), makes its key in memory and hands it straight to
the Worker's secret store. The key is never written to a file or printed.
The account can do nothing until it is invited in Play Console (Users and
permissions, this app only: "View financial data" and "Manage orders").
Order and declarations: docs/GOOGLE_PLAY_MONETIZATION_PLAN.md.
"""
import base64
import json
import pathlib
import shutil
import subprocess
import sys
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
OPS = ROOT.parent / 'Game-Management' / 'play'
LIVE = 'https://shootingstar-online.chikinx1.workers.dev'
PROJECT = 'raviok-games'
NAME = 'purrtectors-shop'
ACCOUNT = f'{NAME}@{PROJECT}.iam.gserviceaccount.com'
SECRET = 'PLAY_SERVICE_ACCOUNT'

sys.stdout.reconfigure(encoding='utf-8', errors='replace')


def run(args, cwd=ROOT, stdin=None):
    exe = shutil.which(args[0]) or sys.exit(f'{args[0]} 없음')
    return subprocess.run([exe, *args[1:]], cwd=cwd, input=stdin, capture_output=True,
                          text=True, encoding='utf-8', errors='replace')


def wrangler(*args, stdin=None):
    return run(['npx', 'wrangler', *args], ROOT / 'server', stdin)


def has_secret():
    out = wrangler('secret', 'list')
    if out.returncode:
        sys.exit('서버 비밀값 목록을 읽지 못했습니다: ' + out.stderr[-300:])
    return any(s['name'] == SECRET for s in json.loads(out.stdout[out.stdout.index('['):]))


def google(method, path, body=None):
    token = run(['gcloud', 'auth', 'print-access-token']).stdout.strip()
    req = urllib.request.Request(
        f'https://iam.googleapis.com/v1/{path}', method=method,
        data=None if body is None else json.dumps(body).encode(),
        headers={'Authorization': f'Bearer {token}', 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        if e.code == 404 and method == 'GET':
            return None
        sys.exit(f'구글이 거절했습니다 {e.code}: {json.loads(e.read())["error"]["message"]}')


def account():
    return google('GET', f'projects/{PROJECT}/serviceAccounts/{ACCOUNT}')


def live_state():
    req = urllib.request.Request(f'{LIVE}/api/shop/state', data=b'{"build": 99999}', method='POST', headers={
        'User-Agent': 'shop-check', 'Content-Type': 'application/json', 'Origin': LIVE})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        return {'error': e.code}


def goods(*flags):
    return run([sys.executable, 'play_iap_create.py', 'purrtectors', *flags], OPS).stdout.strip()


def show():
    print('서버 전용 구글 계정:', '있음' if account() else '아직 없음')
    print('서버에 넣은 열쇠:', '있음' if has_secret() else '아직 없음')
    print('서버 판매 상태:', live_state())
    print('구글 상품\n' + goods())


def key(commit):
    if has_secret():
        sys.exit('서버에 이미 열쇠가 있습니다. 바꾸려면 먼저 wrangler secret delete 로 지우세요.')
    if not commit:
        print(f'할 일: 구글 계정 {ACCOUNT} 만들기 → 열쇠 1개를 만들어 서버 비밀값 {SECRET}에 바로 넣기')
        return
    if not account():
        google('POST', f'projects/{PROJECT}/serviceAccounts', {
            'accountId': NAME, 'serviceAccount': {'displayName': 'Purrtectors shop receipts'}})
    made = google('POST', f'projects/{PROJECT}/serviceAccounts/{ACCOUNT}/keys', {})
    secret = base64.b64decode(made['privateKeyData']).decode()
    put = wrangler('secret', 'put', SECRET, stdin=secret)
    if put.returncode:
        # a key nobody holds must not stay valid
        google('DELETE', made['name'])
        sys.exit('서버에 넣지 못해 만든 열쇠를 지웠습니다: ' + put.stderr[-300:].replace(secret, ''))
    print(f'넣었습니다. 이제 Play Console 사용자 및 권한에서 {ACCOUNT} 을 초대합니다(이 앱만, 재무 데이터 보기·주문 관리).')


def sell(commit):
    if commit and not live_state().get('google'):
        sys.exit('서버가 아직 구글 영수증을 확인할 수 없어 판매를 켜지 않습니다. key 단계를 먼저 합니다.')
    print(goods('--activate', *(['--commit'] if commit else [])))


def stop(commit):
    print(f'할 일: 서버 비밀값 {SECRET} 지우기(앱은 다음 실행부터 상품을 내림)')
    if commit:
        out = wrangler('secret', 'delete', SECRET, stdin='y\n')
        print('지웠습니다' if not out.returncode else '실패: ' + out.stderr[-300:])


if __name__ == '__main__':
    commit = '--commit' in sys.argv
    steps = [a for a in sys.argv[1:] if not a.startswith('--')]
    if not steps:
        show()
    elif steps[0] in ('key', 'sell', 'stop'):
        {'key': key, 'sell': sell, 'stop': stop}[steps[0]](commit)
    else:
        sys.exit(__doc__)
