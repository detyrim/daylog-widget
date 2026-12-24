"""지어낸 기록으로만 시험한다."""

import json
import os
import stat
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from datetime import date
from http.server import ThreadingHTTPServer
from zoneinfo import ZoneInfo

import serve

TODAY = date(2030, 1, 14)


def row(kind, key, day, **fields):
    return {"kind": kind, "key": key, "day": day, "fields": fields}


def run(a, b, seen):
    return {"kind": "run", "of": "activity", "from": a, "to": b, "saved_at": seen + "T12:00:00+00:00"}


class LogTest(unittest.TestCase):
    def payload(self, rows, tail=""):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "log.jsonl")
            with open(path, "w", encoding="utf-8") as fh:
                fh.write("".join(json.dumps(r) + "\n" for r in rows) + tail)
            return serve.log_payload(path, TODAY)

    def tile(self, p, label):
        return next((t["text"], t["day"]) for t in p["tiles"] if t["label"] == label)

    def test_newest_value_and_latest_revision(self):
        p = self.payload([row("sleep", "2030-01-13", "2030-01-13", sleep_s=20000), row("sleep", "2030-01-14", "2030-01-14", sleep_s=3600),
                          row("sleep", "2030-01-14", "2030-01-14", sleep_s=25200)])
        self.assertEqual(self.tile(p, "수면"), ("7.0h", "2030-01-14"))

    def test_missing_and_old_values_stay_missing(self):
        p = self.payload([row("hrv", "2029-12-31", "2029-12-31", hrv_ms=60)])
        self.assertEqual([t["text"] for t in p["tiles"]], [None] * 4)
        self.assertEqual(p["bars"]["values"], [None] * 14)

    def test_rest_day_only_after_that_day_was_fetched(self):
        bars = self.payload([run("2030-01-10", "2030-01-14", "2030-01-13")])["bars"]["values"]
        self.assertEqual(bars[-5:], [0, 0, 0, None, None])

    def test_daily_sum_and_unknown_load(self):
        p = self.payload([row("activity", "1", "2030-01-12", load=40, duration_s=1800), row("activity", "2", "2030-01-12", load=30, duration_s=900),
                          row("activity", "3", "2030-01-13", duration_s=600)])
        self.assertEqual(p["bars"]["values"][-3:], [70, None, None])
        self.assertEqual(self.tile(p, "운동"), ("10분", "2030-01-13"))

    def test_cut_last_line_is_skipped_but_broken_middle_stops(self):
        self.assertEqual(self.tile(self.payload([row("hrv", "a", "2030-01-14", hrv_ms=61)], '{"kind": "hr'), "HRV")[0], "61ms")
        with self.assertRaises(ValueError):
            self.payload([], '{"kind": "hr\n' + json.dumps(row("hrv", "a", "2030-01-14", hrv_ms=61)) + "\n")


    def test_zone_decides_when_a_day_ended(self):
        # 1/13 16:00 UTC는 서울에서 이미 1/14다
        late = {"kind": "run", "of": "activity", "from": "2030-01-13", "to": "2030-01-13", "saved_at": "2030-01-13T16:00:00+00:00"}
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "log.jsonl")
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(json.dumps(late) + "\n")
            last = lambda name: serve.log_payload(path, TODAY, ZoneInfo(name))["bars"]["values"][-2]
            self.assertEqual((last("Asia/Seoul"), last("UTC")), (0, None))

    def test_only_made_up_numbers_are_marked_sample(self):
        self.assertTrue(serve.demo_payload(TODAY)["sample"])
        self.assertNotIn("sample", self.payload([]))


class KeyTest(unittest.TestCase):
    def test_key_is_private_and_kept(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "data", "key")
            first = serve.load_key(path)
            self.assertGreaterEqual(len(first), 32)
            self.assertEqual(first, serve.load_key(path))
            if os.name == "posix":
                self.assertEqual(stat.S_IMODE(os.stat(path).st_mode), 0o600)
                os.chmod(path, 0o644)
                with self.assertRaises(SystemExit):
                    serve.load_key(path)


class ServerTest(unittest.TestCase):
    KEY = "k" * 43

    def setUp(self):
        self.payload = serve.demo_payload
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), serve.handler(self.KEY, lambda t: self.payload(t)))
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def get(self, path="/api/widget", key=KEY):
        headers = {"Authorization": "Bearer " + key} if key else {}
        try:
            with urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:%d%s" % (self.server.server_port, path), headers=headers)) as r:
                return r.status, json.load(r), r.headers
        except urllib.error.HTTPError as e:
            with e:
                return e.code, json.load(e), e.headers

    def test_right_key(self):
        status, body, headers = self.get()
        self.assertEqual((status, len(body["tiles"]), len(body["bars"]["values"])), (200, 4, 14))
        self.assertEqual(headers["Cache-Control"], "no-store")

    def test_wrong_or_no_key_and_other_path(self):
        self.assertEqual(self.get(key="x" * 43)[0], 401)
        self.assertEqual(self.get(key=None)[0], 401)
        self.assertEqual(self.get("/other", key=None)[0], 401)
        self.assertEqual(self.get("/server/data/key")[0], 404)

    def test_unreadable_log_hides_the_reason(self):
        def broken(today):
            raise ValueError("비밀 경로")
        self.payload = broken
        status, body, _ = self.get()
        self.assertEqual((status, body), (500, {"error": "unavailable"}))


if __name__ == "__main__":
    unittest.main()
