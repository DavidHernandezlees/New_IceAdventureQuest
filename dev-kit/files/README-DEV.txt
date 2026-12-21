Ice Adventure Quest 2.0   |   Offline Android development on Windows x64

Extract to a short, writable path, ideally C:\IAQDev on NTFS. Allow 25 GB of free
disk space for extraction and native builds. The development kit is self-contained
and does not include an Android emulator or system image.

FIRST BUILD
  1. Start VERIFY.cmd. It checks the SDK, compiler, Gradle and dependency cache.
  2. Start EDIT.cmd to open project in portable Visual Studio Code with C++ tools.
  3. Run BUILD-ARM64.cmd for 64-bit ARM phones, or BUILD-ARMV7.cmd for 32-bit ARM.
     The first build compiles the whole engine and can take several minutes.
  4. To test, connect one unlocked Android phone using a USB data cable. Enable
     USB debugging and approve the computer. BUILD-AND-RUN.cmd builds for that
     device, installs the app, copies its matching OBB and opens the game.
     To choose a device in a terminal, set ANDROID_SERIAL to its ADB serial.
     Google USB drivers are under sdk\extras\google\usb_driver. Other brands
     may need their own Windows driver. Check this before going offline.

Use the kit's root launchers to keep the build offline. Run EDIT.cmd shell
for a terminal configured with the kit paths. In that terminal you can run
gradlew.bat --offline :app:assembleDebug -PgameAbi=arm64-v8a
or use git, python, cmake, ninja and adb directly. The source is a snapshot.
If you want local version history, initialize a repository in project.

ENGINE AND ASSETS
  See ENGINE-GUIDE.txt for an example you can reverse. Open EDIT.cmd house
  in a terminal to run the bundled Playhouse Studio source with Python and Tk.
  Python and Pillow cover catalog and ordinary image work. Optional 3D baking
  scripts require Blender. Compiling the Android game uses the supplied art.

TOOL LOCATIONS
  project\                 Game source, Cocos2d-x 3.17.2, engine dependencies,
                           resources, Android and Windows projects, tests
  sdk\                     Android SDK and sources 29, Build Tools 30.0.3,
                           NDK r19 (19.0.5232133), CMake 3.10.2 and Ninja,
                           command-line tools 12.0, platform tools and ADB
  jdk8\                    Java 8 for Gradle and the game
  jdk17\                   For modern SDK management commands only
  gradle-home\             Gradle 6.7.1, Android Gradle Plugin 4.2.2, AAPT2,
                           Play Billing and transitive libraries
  editor\, git\, python\   Portable VS Code with C++ tools, MinGit, Python/Tk
  extras\                  Microsoft Visual C++ x64 runtime installer if needed
  ready\                   Reference ARM64 debug APK and matching OBB
  state\                   Created on first use. Keep private, including any
                           locally generated debug signing key.

For development, start with BUILD-AND-RUN.cmd so updates use the same local
signing key. The reference APK uses a different test signature. If an older
copy has a different signature, Android will refuse to update it. Back up
any important saves before removing an installed copy.

The Android toolchain can build without Android Studio. Native Windows desktop
builds of the Win32 project use Visual Studio 2022 and its Windows SDK.
External services and Play purchases need connectivity. New dependencies must
be fetched online before offline use. Do not publish this private transfer.

Source revision 0368d8de4f7ab19e02120169e5f7a3e0b13d1853
The kit's run-android.cmd adds --offline, --no-daemon and --max-workers=2.
