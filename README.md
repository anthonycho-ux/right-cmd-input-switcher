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

## Karabiner-Elements와 함께 쓸 때

`right-cmd-switcher`의 `--mode keydown`을 사용할 경우, `~/.config/karabiner/karabiner.json`의 기존 `Right Command tap = Ctrl+Space` 룰을 비활성화해야 중복 전환을 막을 수 있습니다.
