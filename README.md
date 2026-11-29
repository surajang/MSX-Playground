# MSX Playground
 Fun projects with CF-1200 MSX computer

## macOS에서 테스트 카트리지 빌드

저장소 루트에서 실행합니다. Xcode Command Line Tools가 필요하며,
`xcrun --find clang++`가 실패하면 `xcode-select --install`로 설치합니다.

```sh
mkdir -p build
git clone --depth 1 --branch v1.24.0 --recurse-submodules --shallow-submodules \
  https://github.com/z00m128/sjasmplus.git build/sjasmplus-src
make -C build/sjasmplus-src -j "$(sysctl -n hw.logicalcpu)"
make
```

`make`는 프로젝트에 설치한 sjasmplus를 우선 사용합니다. 이미 `PATH`에
sjasmplus가 있으면 설치 단계를 건너뛰고 `make`를 실행해도 됩니다.

빌드 결과는 `build/hello.rom`입니다. 다음 명령으로 openMSX의 내장
C-BIOS MSX2+를 카트리지가 꽂힌 상태로 부팅합니다.

```sh
/Applications/openMSX.app/Contents/MacOS/openmsx -machine C-BIOS_MSX2+ -cart build/hello.rom
```

부팅 후 텍스트 화면에 `Hello world!`가 나타나며 기기를 리셋할 때까지
표시됩니다.

## MSX1 그래픽 데모

`make build/starfield.rom`으로 16 KiB 카트리지를 빌드합니다. MSX1의
`SCREEN 2`(256×192)에서 별 42개가 세 가지 속도로 왼쪽으로 흐릅니다.
가장 빠른 별 14개 중 7개는 3×3 픽셀이고, 나머지 별은 2×2 픽셀입니다.
가운데에는 `SURAJANG` 스프라이트 로고가 고정되어 있고, 하단의
`MSX PLAYGROUND   Z80 DEMO` 문구는 프레임마다 한 픽셀씩 왼쪽으로 이동합니다.
색상은 고정하고, 로고와 문구의 디더 패턴 및 표시할 별의 수를 아홉 단계로
바꿔 페이드 인·아웃을 만듭니다. 장면은 512프레임마다 반복됩니다.

```sh
/Applications/openMSX.app/Contents/MacOS/openmsx -machine C-BIOS_MSX1 -cart build/starfield.rom
```

CF-1200 시스템 ROM을 등록했다면 `-machine National_CF-1200`으로,
50 Hz 동작을 확인하려면 `-machine C-BIOS_MSX1_EU`로 실행합니다.
