"""What the running game sends back, and the small document it reads.

  python tools/ops.py report [days]      players, first flights, ads, errors, letters
  python tools/ops.py live               show the live document
  python tools/ops.py live set FILE      replace it (JSON, see docs/SERVICE_PROFILE.md)
  python tools/ops.py live clear         no notice, no maintenance, built-in numbers

Reads and writes the D1 database `shootingstar-online` through wrangler.
"""
import json
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.stdout.reconfigure(encoding='utf-8', errors='replace')


def d1(sql):
    with tempfile.TemporaryDirectory(dir=ROOT / '.local') as box:
        file = Path(box) / 'q.sql'
        file.write_text(sql, encoding='utf-8')
        # --file never prints rows, so reads go through --command
        read = sql.lstrip().upper().startswith(('SELECT', 'WITH'))
        args = ['--command', ' '.join(sql.split())] if read else ['--file', str(file)]
        out = subprocess.run([shutil.which('node'), 'node_modules/wrangler/bin/wrangler.js', 'd1', 'execute',
                              'shootingstar-online', '--remote', '--yes', '--json', *args],
                             cwd=ROOT / 'server', capture_output=True, text=True, encoding='utf-8')
    if out.returncode:
        raise SystemExit((out.stderr or out.stdout)[-1500:])
    text = out.stdout
    return json.loads(text[text.index('['):])[0].get('results', []) if read else None


def table(title, rows):
    print(f'\n## {title}')
    for r in rows or [{'': '없음'}]:
        print('  ' + ' · '.join(f'{k} {v}'.strip() for k, v in r.items()))


def report(days):
    since = int(time.time()) - days * 86400
    table(f'최근 {days}일 날짜별', d1(f'''SELECT day AS 날짜, COUNT(DISTINCT install) AS 사람,
      SUM(name='flight_start') AS 출격, SUM(name='flight_end' AND label='win') AS 지킴
      FROM ops_events WHERE at>={since} GROUP BY day ORDER BY day'''))
    table('첫 판까지 (기간 안에 처음 온 사람)', d1(f'''WITH f AS (SELECT install, MIN(at) AS t FROM ops_events GROUP BY install HAVING t>={since}),
      e AS (SELECT o.* FROM ops_events o JOIN f ON f.install=o.install)
      SELECT (SELECT COUNT(*) FROM f) AS 처음,
      COUNT(DISTINCT CASE WHEN name='story_done' THEN install END) AS 이야기끝,
      COUNT(DISTINCT CASE WHEN name='flight_start' THEN install END) AS 첫출격,
      COUNT(DISTINCT CASE WHEN name='flight_end' AND label='win' THEN install END) AS 첫지킴,
      COUNT(DISTINCT CASE WHEN name='flight_start' AND value>=1 THEN install END) AS 둘째출격 FROM e'''))
    table('다음 날 다시 온 사람', d1(f'''WITH f AS (SELECT install, MIN(day) AS d FROM ops_events GROUP BY install HAVING MIN(at)>={since})
      SELECT f.d AS 처음온날, COUNT(DISTINCT f.install) AS 사람, COUNT(DISTINCT o.install) AS 다음날
      FROM f LEFT JOIN ops_events o ON o.install=f.install AND o.day=date(f.d,'+1 day') GROUP BY f.d ORDER BY f.d'''))
    table('광고', d1(f'''SELECT label AS 자리, SUM(name='ad_offer') AS 보임, SUM(name='ad_result' AND value=1) AS 받음,
      SUM(name='ad_result' AND value=0) AS 닫음, SUM(name='ad_result' AND value<0) AS 광고없음 FROM ops_events WHERE at>={since} AND name IN('ad_offer','ad_result') GROUP BY label'''))
    table('상점', d1(f'''SELECT name AS 일, label AS 무엇, COUNT(*) AS 번, COUNT(DISTINCT install) AS 사람
      FROM ops_events WHERE at>={since} AND name IN('shop_open','buy_try','buy_result','recovered') GROUP BY name,label'''))
    table('오류', d1(f'''SELECT hits AS 번, version AS 버전, platform AS 기기, substr(message,1,160) AS 내용, id
      FROM ops_errors WHERE last>={since} ORDER BY hits DESC LIMIT 15'''))
    table('의견', d1(f'''SELECT datetime(at+32400,'unixepoch') AS 때, platform AS 기기, version AS 버전, message AS 내용
      FROM ops_feedback WHERE at>={since} ORDER BY at DESC LIMIT 30'''))


def live(args):
    if not args:
        rows = d1('SELECT body FROM ops_live WHERE id=1')
        print(rows[0]['body'] if rows else '비어 있음 (앱에 들어 있는 값을 쓴다)')
        return
    if args[0] == 'clear':
        d1('DELETE FROM ops_live')
    elif args[0] == 'set':
        body = json.dumps(json.loads(Path(args[1]).read_text(encoding='utf-8')), ensure_ascii=False)
        d1("INSERT INTO ops_live VALUES(1,'%s',%d) ON CONFLICT(id) DO UPDATE SET body=excluded.body,at=excluded.at;"
           % (body.replace("'", "''"), int(time.time())))
    else:
        raise SystemExit(__doc__)
    print('바꿨습니다. 앱은 다음에 켤 때 읽습니다.')


if __name__ == '__main__':
    command, *rest = sys.argv[1:] or ['report']
    if command == 'report':
        report(int(rest[0]) if rest else 7)
    elif command == 'live':
        live(rest)
    else:
        raise SystemExit(__doc__)
