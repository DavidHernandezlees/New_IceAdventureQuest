#!/usr/bin/env bash
# Run on an isolated Linux CI runner with the Android 10 x86 image installed.
set -euo pipefail
export ANDROID_AVD_HOME="$RUNNER_TEMP/avd"
export ANDROID_SERIAL=emulator-5580
mkdir -p "$ANDROID_AVD_HOME/IAQ29.avd"
printf 'avd.ini.encoding=UTF-8\npath=%s/IAQ29.avd\ntarget=android-29\n' "$ANDROID_AVD_HOME" > "$ANDROID_AVD_HOME/IAQ29.ini"
cat > "$ANDROID_AVD_HOME/IAQ29.avd/config.ini" <<'AVD'
avd.ini.encoding=UTF-8
AvdId=IAQ29
avd.ini.displayname=IAQ29
image.sysdir.1=system-images/android-29/default/x86/
abi.type=x86
hw.cpu.arch=x86
tag.id=default
tag.display=Default
hw.lcd.width=1280
hw.lcd.height=720
hw.lcd.density=240
hw.initialOrientation=landscape
hw.keyboard=yes
hw.mainKeys=no
hw.gpu.enabled=yes
hw.gpu.mode=auto
hw.cpu.ncore=2
hw.ramSize=2048
vm.heapSize=256
disk.dataPartition.size=4096M
skin.dynamic=yes
skin.name=1280x720
skin.path=1280x720
showDeviceFrame=no
PlayStore.enabled=false
hw.sdCard=no
AVD

if ! test -w /dev/kvm; then sudo setfacl -m u:"$(id -un)":rw /dev/kvm; fi
adb start-server
"$ANDROID_HOME/emulator/emulator" -avd IAQ29 -no-window -port 5580 -gpu swiftshader -no-snapshot -no-audio -no-boot-anim -no-metrics > "$RUNNER_TEMP/avd.log" 2>&1 &
emu=$!
trap 'tail -30 "$RUNNER_TEMP/avd.log"; adb -s emulator-5580 emu kill || true' EXIT
for attempt in {1..150}; do
  kill -0 "$emu" || exit 1
  if adb shell getprop sys.boot_completed 2>/dev/null | grep -q 1; then break; fi
  sleep 2
done
adb shell getprop sys.boot_completed | grep -q 1
adb emu avd name | grep -q IAQ29
test "$(adb shell getprop ro.build.version.sdk)" = 29
adb shell getprop ro.product.cpu.abilist
adb shell input keyevent 82
id=com.iceadventurequest.frosttrail
out=proj.android/app/build/outputs
apk="$out/apk/debug/app-debug.apk"
obb=$(unzip -p "$apk" assets/game-obb.properties | sed -n 's/^name=//p')
[[ "$obb" == main.*."$id".obb && "$obb" != */* ]]
adb install -r "$apk"
adb shell mkdir -p "/sdcard/Android/obb/$id"
adb push "$out/obb/debug/$obb" "/sdcard/Android/obb/$id/$obb"
adb shell am start -W -n "$id/com.iceadventurequest.game.GameActivity"
sleep 25
adb logcat -d -b crash | tail -30
if adb logcat -d -s IceQuest | grep -F 'Cannot load '; then exit 1; fi
adb shell pidof "$id"
adb shell dumpsys window | grep -E 'mCurrentFocus|mFocusedApp' | grep 'GameActivity'
adb shell dumpsys SurfaceFlinger --list | grep 'SurfaceView' | grep 'GameActivity'
adb exec-out screencap -p > "$RUNNER_TEMP/game.png"
python3 - <<'PY'
import os,struct,pathlib
p=pathlib.Path(os.environ['RUNNER_TEMP'])/'game.png'
width,height=struct.unpack('>II', p.read_bytes()[16:24])
print('Landscape frame', width, height, 'bytes', p.stat().st_size)
assert width>height and p.stat().st_size>50000
PY
