<img src="icon.png" width="96" alt="DeckWake">

# DeckWake

맥 메뉴 막대에서 가까이 있는 **Steam Deck OLED**를 Bluetooth Classic으로 깨우는 앱입니다. 덱에 별도 프로그램을 설치할 필요가 없습니다.

[Mac용 v0.4 다운로드](https://github.com/otrivert/DeckWake/releases/download/v0.4/DeckWake-0.4-Mac.zip) · [릴리스와 SHA-256](https://github.com/otrivert/DeckWake/releases/tag/v0.4)

## 실행 환경

- 배포 파일은 Apple Silicon 맥과 macOS 27.2 이상을 대상으로 빌드했습니다.
- macOS 27.4와 Steam Deck OLED 조합에서 절전 복귀를 확인했습니다. LCD 모델과 다른 OS 버전은 미검증입니다.
- Bluetooth 통신 범위 안에서 사용하세요. 전원이 완전히 꺼진 덱은 지원하지 않습니다.

## 처음 사용하기

1. 기존 DeckWake가 실행 중이면 종료하고 이전 버전을 별도 폴더에 보관하세요.
2. ZIP을 풀고 DeckWake.app을 응용 프로그램으로 옮겨 실행하세요. 로컬 임시 서명 빌드로 Apple 공증을 받지 않아 macOS가 실행을 차단할 수 있습니다. 이 경우 아래의 소스 빌드를 이용할 수 있습니다.
3. 맥과 켜진 덱을 Bluetooth로 페어링하고 덱에서 맥의 절전 해제를 허용하세요. 맥에서 Bluetooth 접근을 요청하면 허용하세요.
4. 맥 메뉴 막대의 게임패드 아이콘 → **스팀덱 선택**에서 해당 덱을 선택하세요. 창이나 Dock 아이콘은 나타나지 않습니다.
5. 덱이 절전 상태일 때 메뉴의 **기기 이름 + 깨우기**를 누르세요. 연결 시험은 필요 없습니다.

## 상태와 진단

연결 감지는 덱이 실제로 깨어났다는 보장이 없습니다. 반대로 진단 기록에 HID 제어 채널 오류가 있어도 Bluetooth 연결 요청으로 덱이 깨어날 수 있습니다. 실제 화면을 먼저 확인하세요. 최대 25초 후에도 반응이 없으면 페어링과 절전 해제 허용을 확인하고 메뉴에서 **진단 기록 복사**를 선택하세요.

채널 연결에 성공하면 게임패드 10번 버튼 입력을 보낼 수 있으므로 다른 기기를 선택하지 마세요. 선택한 기기 이름과 주소는 맥에 저장하며 **스팀덱 선택 → 선택 지우기**로 지울 수 있습니다. 진단 기록은 메모리에 최대 80줄만 보관합니다.

이전 버전으로 돌아가려면 메뉴에서 DeckWake를 종료한 뒤 보관한 앱을 실행하세요.

## 소스 빌드

Xcode Command Line Tools가 설치된 맥에서 저장소 루트의 다음 명령을 실행하세요.

```sh
bash build.sh
```

빌드 스크립트는 DeckWake.app을 생성하고 임시 서명, 자체 검사, ZIP 검사를 수행합니다. 자체 검사는 실제 Bluetooth 복귀 시험을 포함하지 않습니다.
