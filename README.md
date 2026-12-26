# right-cmd-input-switcher

macOS에서 **Right Command** 키로 한영 입력 소스(`ABC` ↔ `Korean.2SetKorean`)를 **20ms 이내**로 전환하기 위한 초저지연 네이티브 데몬 및 검증 도구입니다.

## 왜 기존 방식은 느린가?

1. **Karabiner `to_if_alone`의 키 업(Release) 대기**: `to: right_command` + `to_if_alone: Ctrl+Space` 조합은 키를 **뗄 때**까지 기다려야 하므로 사람의 탭 시간(약 60~120ms)만큼 무조건 지연이 발생합니다.
2. **`Ctrl+Space` (SymbolicHotKey 60) 경유 오버헤드**: 가상 HID → WindowServer → SymbolicHotKey → TextInputMenuAgent/IMK 경로를 거치며 추가 지연 및 빠른 타이핑 시 키 씹힘이 발생할 수 있습니다.

## 해결 방식

- **`CGEventTap` (`flagsChanged`, keycode `54`)**: 키를 누르는 순간(`keydown` 모드, 기본값) 즉시 감지합니다.
- **사전 캐시된 `TISSelectInputSource`**: 데몬 시작 시 `ABC`와 `Korean.2SetKorean` 핸들을 미리 캐시하고 HIToolbox를 워밍업해, 실제 전환 호출 시간을 **1~12ms** 수준으로 낮춥니다.

## 빌드 및 벤치마크

```bash
make build
make bench
make verify
```

## 실행 (수동 테스트)

`CGEventTap` 사용을 위해 실행 터미널(또는 바이너리)에 **시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용(Accessibility)** 권한이 필요합니다.

```bash
# 즉시 전환 모드 (keydown, < 20ms)
./.build/right-cmd-switcher --mode keydown --verbose

# Right Command 조합키(Cmd+C 등)를 유지해야 하는 경우 (release 시 전환)
./.build/right-cmd-switcher --mode tap --verbose
```

## 테스트

```bash
make bench       # TISSelectInputSource 전환 지연 벤치마크
make test-loop   # 합성 Right Command 탭으로 "탭 1회 = 전환 1회" 회귀 검증
./.build/test-loop --taps 10 --interval-ms 800
```

`test-loop`은 keycode 54 `flagsChanged` 이벤트(디바이스 마스크 포함)를 합성으로 보내고, 시스템의 선택된 입력 소스(`com.apple.HIToolbox`의 `AppleSelectedInputSources`)가 **정확히 한 번** 바뀌는지 확인합니다. 두 번 전환되면(예전 Karabiner + 데몬 충돌) `FAIL (double toggle)`로 잡힙니다.

## Karabiner-Elements와 함께 쓸 때

`--mode keydown`을 사용할 때는 Karabiner-Elements의 Right Command 룰(`to_if_alone` → Ctrl+Space)을 **반드시 제거**해야 중복 전환을 막을 수 있습니다. 이 머신에서는 Karabiner-Elements를 완전히 제거했고, `right-cmd-switcher` 데몬만 단독으로 동작합니다.

참고: Karabiner-Elements의 DriverKit 시스템 확장은 SIP 때문에 CLI로 제거되지 않습니다. `시스템 설정 → 일반 → 로그인 항목 및 확장 → 드라이버 확장`에서 끄고 재부팅하면 정리됩니다.
