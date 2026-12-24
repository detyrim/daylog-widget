# daylog-widget

An iPhone home screen widget that shows your own numbers, from a server you run yourself.

[한국어](README.ko.md)

<img src="docs/widget.png" width="860" alt="A small and a medium widget with made-up sleep, HRV, heart rate and workout time, and 14 days of training load">

I have a private app for my sleep and training records. Most days I only want to see a few numbers from it, and opening an app for that felt like too much. So I put them on the home screen.

I started with what it shouldn't do. It doesn't give me a score, it doesn't fill in missing values, and it doesn't pass off an old value as today's.

This is a rebuilt version of the widget I use, with the parts that only fit my app taken out.

## Try it

You need a Mac with Python 3.9 or later, and Xcode with an iOS 26 or later simulator. You don't need an iPhone.

```bash
git clone https://github.com/detyrim/daylog-widget.git
cd daylog-widget
python3 server/serve.py
```

Leave that server running. It returns made-up numbers.

1. Open `DaylogWidget.xcodeproj`, choose an iPhone simulator and run it.
2. In the app, enter `http://127.0.0.1:8788` and the key, then tap "연결" (connect). The server creates the key in `server/data/key` the first time it starts. `pbcopy < server/data/key` copies it.
3. Touch and hold the home screen and add the Daylog widget.

The widget says "예시" (sample) before you connect, and also when the server's numbers are made up. The app and widget text is in Korean.

## What it shows

- Up to four numbers and 14 days of bars.
- "어제" (yesterday) or a date next to any number that isn't from today.
- "연결 안 됨" (not connected) when it can't reach the server, with the last values and their dates.
- Whatever you like. The server sets the names and values, so they don't have to come from Garmin.

<img src="docs/states.png" width="860" alt="The widget when it can't connect, and when some values are from earlier days">

## How it works

```mermaid
flowchart LR
  L[Your log file] --> S[serve.py<br/>your computer]
  S -- only with the right key --> W[Widget<br/>asks about once an hour]
  A[Daylog app<br/>enter address and key] --> K[(iPhone Keychain)]
  K --> W
```

| Rule | Why |
|---|---|
| A missing value is "—", a day with zero load is a faint line, and an unknown day is a dotted circle | They are three different facts |
| No scores or judgements | Bar colour only shows size compared with the biggest of the 14 days |
| The address and key are stored together | So the key can't be sent to a different address |
| Redirects aren't followed | So the key can't follow one |
| The key and the last values stay in this phone's Keychain | So they don't move to iCloud or another device |
| Only https is accepted, except 127.0.0.1 for testing on a Mac | So nobody else can read the numbers on the way |
| Disconnecting, or having the key rejected, also deletes the saved values | So old numbers don't linger. After a rejection you need to disconnect in the app and connect again |
| The server only listens on 127.0.0.1 | So other devices on the same Wi-Fi can't reach it |

## Put it on your iPhone

You need iOS 26 or later.

1. **Signing.** Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and set `DAYLOG_ID` to a bundle identifier of your own and `DAYLOG_TEAM` to your Apple team ID. The file is in `.gitignore`.
2. **Install.** Connect your iPhone and run it from Xcode. With a free Apple account the app stops opening after 7 days, and you have to install it again.
3. **Connection.** Your iPhone needs an https address that reaches the server. I'd use something like [Tailscale Serve](https://tailscale.com/kb/1312/serve), which only connects your own devices. Don't open it on a public address.

   ```bash
   tailscale serve --bg 8788
   ```

4. **Connect.** Enter that https address and the key from `server/data/key` in the app.

To show your Garmin records, stop the demo server with Ctrl+C and start it again with the log made by [daylog-for-garmin](https://github.com/detyrim/daylog-for-garmin). It only reads the file.

```bash
python3 server/serve.py --log ../daylog-for-garmin/data/log.jsonl
```

If your computer and iPhone are in different time zones, add the iPhone's, such as `--zone Asia/Seoul`, so the dates line up.

## Show other numbers

The widget shows anything that answers `GET /api/widget` in this shape. The easiest way is to change `demo_payload` in `server/serve.py`.

```json
{
  "title": "DAYLOG",
  "sample": true,
  "today": "2030-01-14",
  "tiles": [{"label": "Sleep", "text": "6.7h", "day": "2030-01-14"}],
  "bars": {"label": "Load", "values": [40, 0, 120, 0, 90, 30, 0, 110, null, 70, 0, 100, 0, 50]}
}
```

- The widget sends the key as `Authorization: Bearer <key>`. Check it, answer with status 200 and keep the JSON under 20,000 bytes. A 401 means the key was rejected.
- `title` and the `label` in `bars` are 1 to 12 characters.
- `tiles` has 1 to 4 items. The small widget shows the first two. A label is 1 to 8 characters, and a value is up to 8. If there is a value, `day` is required. If there isn't, use `null`.
- `values` has exactly 14 items, oldest first, each from 0 up to but not including 1,000,000. 0 means a day with no load, including a day with no workout recorded. `null` means unknown.
- Set `"sample": true` for made-up numbers. Remove it for real ones.
- If the shape is wrong, the widget shows "연결 안 됨" (not connected) instead.

## Tests

```bash
(cd server && python3 -m unittest)
./preview/run.sh
```

The first line tests the server. The second checks the screens and the connection on a Mac, and redraws the pictures in `docs`.

## Limitations

- I have only checked this public version in the simulator, up to the app storing the key and fetching from the server. I haven't tested the widget on the home screen, a real iPhone or Tailscale with this version. The one on my own iPhone is the version this was built from.
- iOS decides when the widget refreshes. It asks once an hour, but it can take longer.
- If your computer is off, there are no new values.
- The text is in Korean, and the colours stay light in dark mode.
- This is not a medical tool.

My own records, server address and app screens aren't included. Every number in the pictures is made up.

## How it was made

I set the goals and the rules and checked the results. The code was written by an AI coding agent (Claude Code). [How KANG works](https://github.com/detyrim/kang-coach/blob/main/docs/how-it-works.md) shows where this fits.

## Related projects

- [daylog-for-garmin](https://github.com/detyrim/daylog-for-garmin) keeps your Garmin data in one local file, using the official API.
- [day-map](https://github.com/detyrim/day-map) shows one day on a map, on your own computer.
- [subway-gps-fix](https://github.com/detyrim/subway-gps-fix) redraws subway journeys along the rail line.
- [kang-coach](https://github.com/detyrim/kang-coach) is a demo of a coach that answers from measurements and a journal.

## Licence

The code is MIT, see [LICENSE](LICENSE). The Space Mono font is under the [SIL Open Font License](Shared/Fonts/OFL.txt).
