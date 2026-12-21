ICE ADVENTURE QUEST 2.0    |    WINDOWS x64    |    ANDROID 10 EMULATOR

Use a short writable folder, ideally C:\IAQ, on a local NTFS drive. Keep 25 GB
free for this kit, emulator storage and temporary build files. Close Android
Studio and other emulators for the first run. No Internet or phone is required.

PLAY
  Run PLAY.cmd. It prepares the IAQ29 emulator, boots Android 10, installs the
  x86 game and OBB and launches it in landscape. First boot takes several minutes.
  A second launch opens the installed game. Keep the state folder for your saves.
  Close the emulator window when done. Never move the folder while it is running.

BUILD FROM SOURCE
  VERIFY.cmd checks the tools, cached modules and the APK/OBB pair.
  BUILD-X86.cmd rebuilds the debug game without installing it.
  From a terminal in this folder, run PLAY.cmd build to rebuild and test changes.
  The included emulator uses port 5580 and the name IAQ29.
  The default Android debug key is generated locally for emulator testing only.

IF THE EMULATOR DOES NOT BOOT
  Enable CPU virtualization (Intel VT-x or AMD-V) in firmware. In Windows
  Features turn on Windows Hypervisor Platform and restart after the change.
  Close other emulators using ports 5580 and 5581. If necessary, close IAQ29
  and run PLAY.cmd software from Command Prompt for the slow experimental mode.
  Running PLAY.cmd check verifies discovery without booting the Android guest.
  If using a managed computer, ask your administrator about virtualization.

WHAT IS INCLUDED
  project       The full source at 0368d8de4f7ab19e02120169e5f7a3e0b13d1853.
                The kit copy of run-android.cmd adds the offline Gradle flags.
  sdk           Platform 29, Build Tools 30.0.3, NDK r19 (19.0.5232133),
                CMake 3.10.2.4988404, Ninja, platform tools, emulator and
                the Android 10 x86 image.
  jdk8          Windows x64 JDK 8.
  gradle-home   Gradle 6.7.1, Android Gradle Plugin 4.2.2 and Windows dependencies.
  ready         The verified x86 APK and its matching main.28 OBB.
  state         Created on first use. Contains the virtual device and debug key.

Use the kit scripts instead of the online SDK installer. The stock game and
Cocos sources build without Python. If editing content/house.json, regenerate
the matching header with Python 3 as described in project/README.md. Store
purchases, network services and Google Play are outside this offline test.
Keep this personal transfer and its password private.
