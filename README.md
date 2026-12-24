<div align="center">

# daylog-widget

**앱을 열지 않고도, 내 숫자를 아이폰 홈 화면에서 본다.**

<p>
  <img src="https://img.shields.io/badge/iOS-26%2B-63702f?style=flat-square&labelColor=2e3320" alt="iOS 26 이상">
  <img src="https://img.shields.io/badge/서버-python_3.9%2B-63702f?style=flat-square&labelColor=2e3320" alt="서버는 Python 3.9 이상">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-63702f?style=flat-square&labelColor=2e3320" alt="MIT"></a>
</p>

<img src="docs/widget.png" width="860" alt="지어낸 수면, HRV, 심박, 운동 시간과 14일 운동 부하를 보여 주는 작은 위젯과 중간 위젯">

<sub><a href="#바로-해-보기">바로 해 보기</a> · <a href="#이럴-때-쓴다">이럴 때 쓴다</a> · <a href="#왜-만들었나">왜 만들었나</a> · <a href="#정한-규칙">정한 규칙</a> · <a href="#내-아이폰에-넣기">내 아이폰에 넣기</a> · <a href="#다른-숫자를-띄우기">다른 숫자를 띄우기</a> · <a href="#한계">한계</a></sub>

</div>

> **English summary.** An iOS home screen widget (SwiftUI + WidgetKit) that shows up to four numbers and a 14-day bar chart from a server you run yourself. The bundled Python server (standard library only) returns fictional numbers, or reads the local log made by [daylog-for-garmin](https://github.com/detyrim/daylog-for-garmin). The address and key are stored together in the iOS Keychain, on this device only; redirects are refused so the key never follows one. Missing values stay missing, and values from earlier days are labelled with their date. I set the goals and rules and checked the results; the code was written by an AI coding agent (Claude Code). All numbers in this repo are fictional.

## 바로 해 보기

아이폰 없이 맥의 시뮬레이터로 볼 수 있다. Xcode가 필요하다.

```bash
git clone https://github.com/detyrim/daylog-widget.git
cd daylog-widget
python3 server/serve.py        # 지어낸 숫자를 주는 서버. 켜 둔 채로 둔다
```

1. `DaylogWidget.xcodeproj`를 열고 아이폰 시뮬레이터를 골라 실행한다.
2. 앱에 주소 `http://127.0.0.1:8788`과 열쇠를 넣고 "연결"을 누른다. 열쇠는 서버를 처음 켤 때 `server/data/key`에 생긴다(`pbcopy < server/data/key`로 복사한다).
3. 홈 화면을 길게 눌러 Daylog 위젯을 더한다.

연결하기 전에도, 지어낸 숫자를 주는 서버에 연결한 뒤에도 위젯에는 "예시"라고 적힌다. 지어낸 숫자를 내 기록으로 착각하지 않으려고 그렇게 했다.

## 이럴 때 쓴다

| 이런 것이 아쉽다면 | 이렇게 한다 |
|---|---|
| 숫자 하나 보려고 앱을 열고 기다린다 | 홈 화면에 숫자 네 개와 14일 막대를 띄운다 |
| 이 숫자가 오늘 것인지 어제 것인지 모르겠다 | 오늘 값이 아니면 이름 옆에 "어제"나 날짜를 붙인다 |
| 연결이 끊겼는데 옛 숫자가 그대로 보인다 | "연결 안 됨"이라고 적고 마지막 값을 날짜와 함께 보여 준다 |
| 내 건강 숫자를 남의 서버에 올리기 싫다 | 내 컴퓨터의 서버에서 바로 받는다 |
| 가민 말고 다른 숫자를 띄우고 싶다 | 칸 이름과 값을 서버가 정한다. 서버의 답만 바꾸면 된다 |

## 왜 만들었나

나는 잠과 운동 기록을 보는 개인 앱을 쓴다. 그런데 매일 보는 것은 결국 숫자 몇 개다. 그 몇 개를 보려고 매번 앱을 열어야 할까?

그래서 홈 화면에 올렸다. 먼저 정한 것은 무엇을 보여 줄지가 아니라 무엇을 하지 않을지였다. 점수를 매기지 않고, 없는 값을 채우지 않고, 오래된 값을 오늘 값처럼 보여 주지 않는다.

이 저장소는 내가 쓰는 위젯에서 내 앱에만 맞는 부분을 빼고, 누구나 자기 숫자를 넣을 수 있게 다시 만든 것이다.

## 누가 무엇을 했나

**기획과 규칙, 결과 확인은 내가 했고, 코드는 AI 에이전트(Claude Code)가 썼다.**

## 어떻게 움직이나

```mermaid
flowchart LR
  L[내 기록 파일] --> S[serve.py<br/>내 컴퓨터]
  S -- 열쇠가 맞을 때만 --> W[위젯<br/>한 시간쯤마다 요청]
  A[Daylog 앱<br/>주소·열쇠 넣기] --> K[(아이폰 키체인)]
  K --> W
```

### 정한 규칙

| 규칙 | 까닭 |
|---|---|
| 없는 값은 "—", 부하가 0인 날(운동 기록이 없는 날 포함)은 옅은 밑줄, 모르는 날은 점선 동그라미로 둔다 | 셋은 서로 다른 사실이다 |
| 점수나 판단을 넣지 않는다 | 막대 색은 14일 가운데 가장 큰 날에 견준 크기일 뿐이다 |
| 주소와 열쇠를 한 덩어리로 보관한다 | 열쇠가 다른 주소로 나가지 않게 |
| 다른 주소로 넘기는 응답은 따라가지 않는다 | 열쇠가 따라가지 않게 |
| 열쇠와 마지막으로 받은 값은 이 폰의 키체인에만 둔다 | iCloud나 다른 기기로 옮겨 가지 않게 |
| https만 받는다(맥에서 시험할 때 쓰는 127.0.0.1만 예외) | 오가는 숫자를 남이 읽지 못하게 |
| 연결을 끊거나 열쇠가 거절되면 저장해 둔 값도 지운다 | 끊은 뒤에 옛 숫자가 남지 않게. 거절된 뒤에는 앱에서 끊고 다시 연결해야 한다 |
| 서버는 127.0.0.1에서만 연다 | 같은 와이파이의 다른 기기가 닿지 못하게 |

<img src="docs/states.png" width="860" alt="연결이 안 될 때와 지난 값이 섞였을 때의 위젯">

## 내 아이폰에 넣기

1. **서명.** `Config/Local.xcconfig.example`을 `Config/Local.xcconfig`로 복사하고 앱 이름과 팀 번호를 내 것으로 바꾼다. 이 파일은 `.gitignore`에 들어 있다.
2. **설치.** 아이폰을 잇고 Xcode에서 실행한다. 무료 애플 계정으로 넣은 앱은 7일이 지나면 열리지 않으니 다시 설치해야 한다.
3. **길.** 아이폰이 서버에 닿을 https 주소가 필요하다. 나는 [Tailscale Serve](https://tailscale.com/kb/1312/serve)처럼 내 기기끼리만 이어 주는 길을 권한다. 누구나 들어올 수 있는 공개 주소로는 열지 않는 것이 맞다.
   ```bash
   tailscale serve --bg 8788
   ```
4. **연결.** 앱에 그 https 주소와 `server/data/key`의 열쇠를 넣는다.

가민 기록을 띄우려면 [daylog-for-garmin](https://github.com/detyrim/daylog-for-garmin)으로 받은 기록장을 가리킨다. 읽기만 한다.

```bash
python3 server/serve.py --log ../daylog-for-garmin/data/log.jsonl
```

컴퓨터와 아이폰의 시간대가 다르면 `--zone Asia/Seoul`처럼 아이폰 쪽 시간대를 적어 준다. 날짜가 어긋나지 않게 하려는 것이다.

## 다른 숫자를 띄우기

서버가 `GET /api/widget`에 이 모양으로 답하면 무엇이든 뜬다. `server/serve.py`의 `demo_payload`를 고치는 것이 가장 쉽다.

```json
{
  "title": "DAYLOG",
  "sample": true,
  "today": "2030-01-14",
  "tiles": [{"label": "수면", "text": "6.7h", "day": "2030-01-14"}],
  "bars": {"label": "운동 부하", "values": [40, 0, 120, 0, 90, 30, 0, 110, null, 70, 0, 100, 0, 50]}
}
```

- `title`과 `bars`의 `label`은 1글자에서 12글자까지다.
- `tiles`는 1개에서 4개까지다. 작은 위젯에는 앞의 두 개만 나온다. 이름과 값은 8글자까지다. 값이 있으면 `day`도 꼭 넣고, 값이 없으면 `null`을 넣는다.
- `values`는 오래된 날부터 꼭 14개다. 값은 0 이상 100만 미만이다. 0은 부하가 0인 날(운동 기록이 없는 날 포함), `null`은 모르는 날이다.
- 지어낸 숫자라면 `"sample": true`를 넣는다. 화면에 "예시"라고 적힌다. 진짜 숫자를 넣을 때는 이 줄을 뺀다.
- 모양이 다르면 그리지 않고 "연결 안 됨"으로 둔다.

## 시험

```bash
(cd server && python3 -m unittest)  # 서버
./preview/run.sh                    # 맥에서 화면·통신 확인, docs의 그림도 다시 만든다
```

## 한계

- 이 공개판은 시뮬레이터에서만 확인했다. 앱이 열쇠를 보관하고 서버에서 받는 것까지 봤고, 홈 화면에 올린 위젯과 진짜 아이폰, Tailscale 연결은 이 판으로 해 보지 않았다. 내 아이폰에서 쓰는 것은 이 판의 바탕이 된 다른 판이다.
- 위젯이 언제 새로 받을지는 iOS가 정한다. 한 시간마다 부탁하지만 더 늦을 수 있다.
- 컴퓨터가 꺼져 있으면 새 값을 받지 못한다.
- 화면 글자는 한국어이고, 어두운 모드에서도 밝은 색 그대로다.
- 의료용이 아니다.

내 실제 기록과 서버 주소, 내가 쓰는 앱의 화면은 넣지 않았다. 그림의 숫자는 모두 지어낸 것이다.

## 함께 보기

기록을 모으기만 하지 않고 다시 꺼내 쓰려고 만든 것들이다.

| 저장소 | 하는 일 |
|---|---|
| [daylog-for-garmin](https://github.com/detyrim/daylog-for-garmin) | 가민 기록을 공식 통로로 쌓고 한 장으로 본다 |
| [subway-gps-fix](https://github.com/detyrim/subway-gps-fix) | 지하철 구간의 GPS를 노선대로 잇는다 |
| [day-map](https://github.com/detyrim/day-map) | 하루 이동을 내 컴퓨터에서 지도로 본다 |
| [kang-coach](https://github.com/detyrim/kang-coach) | 측정값과 일기를 근거로 답하는 코치(데모) |

## 라이선스

코드는 MIT다([LICENSE](LICENSE)). 글꼴 Space Mono는 [SIL Open Font License](Shared/Fonts/OFL.txt)를 따른다.
