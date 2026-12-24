#!/usr/bin/env python3
"""위젯에 숫자를 주는 작은 서버. 파이썬만 있으면 된다.

    python3 server/serve.py                              # 지어낸 숫자
    python3 server/serve.py --log <daylog-for-garmin>/data/log.jsonl   # 내 가민 기록

- 이 컴퓨터(127.0.0.1)에서만 연다. 폰에서 보려면 README의 Tailscale Serve를 쓴다.
- 열쇠는 처음 켤 때 server/data/key에 만들고 화면에는 찍지 않는다.
- 다른 자료를 띄우려면 payload()가 돌려주는 모양만 맞추면 된다.
"""

import argparse
import hmac
import json
import os
import secrets
import sys
from datetime import datetime, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from zoneinfo import ZoneInfo

KEY_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "key")
DAYS = 14


def demo_payload(today):
    """모두 지어낸 숫자다."""
    t, y = today.isoformat(), (today - timedelta(days=1)).isoformat()
    return dict(shape(today, [("수면", "6.7h", t), ("HRV", "60ms", t), ("쉴 때 심박", "55bpm", t), ("운동", "70분", y)],
                 [40, 0, 120, 0, 90, 30, 0, 110, None, 70, 0, 100, 65, None]), sample=True)


def shape(today, tiles, bars):
    return {"title": "DAYLOG", "today": today.isoformat(),
            "tiles": [{"label": label, "text": text, "day": day} for label, text, day in tiles],
            "bars": {"label": "운동 부하", "values": bars}}


def read_log(path, zone=None):
    """daylog-for-garmin의 기록장을 읽기만 한다. (종류, 번호)마다 가장 나중 판을 쓴다."""
    latest, runs = {}, []
    with open(path, encoding="utf-8") as fh:
        lines = fh.read().split("\n")
    for i, line in enumerate(lines):
        if not line.strip():
            continue
        try:
            row = json.loads(line)
            kind = row["kind"]
            if kind == "run":
                if row["of"] == "activity":
                    seen = datetime.fromisoformat(row["saved_at"]).astimezone(zone).date().isoformat()
                    runs.append((row["from"], row["to"], seen))
            elif kind != "cut":
                latest[(kind, row["key"])] = (row["day"], row["fields"])
        except (ValueError, KeyError, TypeError):
            # 쓰다가 잘린 줄만 넘긴다. 가운데가 깨졌으면 틀린 숫자를 보이지 않고 멈춘다.
            if i == len(lines) - 1 or lines[i + 1].startswith('{"kind": "cut"'):
                continue
            raise ValueError("기록장의 %d번째 줄을 읽지 못했습니다" % (i + 1)) from None
    return latest, runs


def log_payload(path, today, zone=None):
    latest, runs = read_log(path, zone)
    days = [(today - timedelta(days=i)).isoformat() for i in range(DAYS - 1, -1, -1)]

    def newest(kind, field, form):
        """최근 14일 안에서 가장 나중 값. 더 오래된 값은 보이지 않는다."""
        found = [(day, f[field]) for (k, _), (day, f) in latest.items() if k == kind and field in f and days[0] <= day <= days[-1]]
        if not found:
            return None, None
        day, value = max(found)
        return form(value), day

    acts = {}
    for (kind, _), (day, fields) in latest.items():
        if kind == "activity":
            acts.setdefault(day, []).append(fields)
    bars = []
    for d in days:
        todays = acts.get(d, [])
        if todays:      # 부하를 모르는 운동이 섞이면 그날 합은 모른다
            bars.append(sum(f["load"] for f in todays) if all("load" in f for f in todays) else None)
        else:           # 운동이 없는 날은 그날이 끝난 뒤에 받아 온 적이 있을 때만 0으로 적는다
            bars.append(0 if any(a <= d <= b and d < seen for a, b, seen in runs) else None)
    moved = [d for d in days if acts.get(d) and all("duration_s" in f for f in acts[d])]
    minutes = "%d분" % round(sum(f["duration_s"] for f in acts[moved[-1]]) / 60) if moved else None
    return shape(today, [
        ("수면", *newest("sleep", "sleep_s", lambda v: "%.1fh" % (v / 3600))),
        ("HRV", *newest("hrv", "hrv_ms", lambda v: "%.0fms" % v)),
        ("쉴 때 심박", *newest("daily", "resting_hr", lambda v: "%.0fbpm" % v)),
        ("운동", minutes, moved[-1] if moved else None),
    ], bars)


def load_key(path=KEY_FILE):
    """없으면 만든다. 나만 읽을 수 있게 두고, 다른 사람도 읽을 수 있으면 멈춘다."""
    os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
    try:
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "w") as fh:
            fh.write(secrets.token_urlsafe(32))
    except FileExistsError:
        pass
    if os.name == "posix" and os.stat(path).st_mode & 0o077:
        raise SystemExit("열쇠 파일을 다른 사용자도 읽을 수 있습니다. chmod 600 으로 막아 주세요: " + path)
    with open(path, encoding="ascii") as fh:
        key = fh.read().strip()
    if len(key) < 32:
        raise SystemExit("열쇠가 너무 짧습니다. 파일을 지우고 다시 켜면 새로 만듭니다: " + path)
    return key


def handler(key, payload, zone=None):
    class Handler(BaseHTTPRequestHandler):
        timeout = 15

        def reply(self, code, body):
            data = json.dumps(body, ensure_ascii=False).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self):
            sent = (self.headers.get("Authorization") or "").encode("latin-1", "replace")
            if not hmac.compare_digest(sent, b"Bearer " + key.encode()):
                return self.reply(401, {"error": "unauthorized"})
            if self.path != "/api/widget":
                return self.reply(404, {"error": "not found"})
            try:
                body = payload(datetime.now(zone).date())
            except (OSError, ValueError, KeyError, TypeError):
                print("기록을 읽지 못했습니다.", file=sys.stderr)
                return self.reply(500, {"error": "unavailable"})
            self.reply(200, body)

        def log_message(self, *args):
            pass        # 누가 언제 물었는지 남기지 않는다

    return Handler


def main(argv=None):
    p = argparse.ArgumentParser(description="위젯에 숫자를 주는 작은 서버")
    p.add_argument("--log", help="daylog-for-garmin의 log.jsonl. 빼면 지어낸 숫자")
    p.add_argument("--port", type=int, default=8788)
    p.add_argument("--zone", help="하루를 나누는 시간대. 예: Asia/Seoul. 빼면 이 컴퓨터의 시간대")
    a = p.parse_args(argv)
    try:
        zone = ZoneInfo(a.zone) if a.zone else None
    except (KeyError, ValueError, OSError):
        raise SystemExit("모르는 시간대입니다: " + a.zone) from None
    if a.log and not os.path.isfile(a.log):
        raise SystemExit("기록장이 없습니다: " + a.log)
    payload = (lambda today: log_payload(a.log, today, zone)) if a.log else demo_payload
    server = ThreadingHTTPServer(("127.0.0.1", a.port), handler(load_key(), payload, zone))
    print("http://127.0.0.1:%d 에서 %s를 줍니다. 열쇠는 %s 에 있습니다. 끝내려면 Ctrl+C" % (
        a.port, "내 기록" if a.log else "지어낸 숫자", KEY_FILE))
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
