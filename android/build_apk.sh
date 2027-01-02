#!/bin/sh
# build_apk.sh - builds altorb for Android (arm64-v8a and x86_64): an APK of altospin, the Spinel build of altorb
#
#   sh android/build_apk.sh            -> android/build/altorb-debug.apk (signed with a debug key made here)
#   ABIS=arm64-v8a sh android/build_apk.sh       only for phones (smaller, faster to build)
#   For a release, sign with the release key (kept by the maintainer, never in the repository):
#     KEYSTORE=altospin-release.jks KEY_ALIAS=altospin KEYSTORE_PASS=... sh android/build_apk.sh
#       -> android/build/altorb-VERSION.apk (VERSION: android:versionName in AndroidManifest.xml;
#          raise versionCode and versionName there for each release)
#
#   Needs (paths can be given as below):
#     ANDROID_NDK   the Android NDK (r27c was used)                default /opt/android/android-ndk-r27c
#     ANDROID_SDK   the SDK with platforms;android-34 and build-tools;35.0.0 (d8 of 34 fails on JDK 21)
#                                                                  default /opt/android/sdk
#     SDL2_SRC      the SDL 2 sources (release-2.30.10 was used)  default ../SDL2 next to altorb
#     SPINEL        the Spinel compiler, with its lib/ beside it  default ../spinel/spinel next to altorb
#     a JDK (javac, jar, keytool) and ruby (to write the download list from fetch_list.rb)
#
#   What goes in:
#     lib/ABI/libmain.so       altospin (spinel/altospin.rb through Spinel's C) and native/android_main.c,
#                              which SDL's Java side (SDLActivity) starts
#     lib/ABI/libSDL2.so, libc++_shared.so
#     lib/ABI/libsetupspin.so  spinel/setupspin.rb as a program (not a library): SetupActivity runs it
#     assets/fetch.txt         what to download: "rom|disk NAME SHA-256 URL", from fetch_list.rb
#     assets/setup/, assets/st72samples/, assets/pygmalion/source/   altorb's own files the setup steps use
#     assets/docs/, viewer.html, marked.min.js   the manuals and what shows them
#     classes.dex              SDL's Java sources and java/jp/sumim/altorb/*.java
#   No Xerox file goes in: the app downloads the ROMs and disks itself (SetupActivity).
set -e
cd "$(dirname "$0")"
HERE=$(pwd)
TOP=$(cd .. && pwd)
NDK=${ANDROID_NDK:-/opt/android/android-ndk-r27c}
SDK=${ANDROID_SDK:-/opt/android/sdk}
SDL=${SDL2_SRC:-$TOP/../SDL2}
SPINEL=${SPINEL:-$TOP/../spinel/spinel}
SPN=$(cd "$(dirname "$SPINEL")" && pwd)
NDKB=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
BT=$SDK/build-tools/35.0.0
AJ=$SDK/platforms/android-34/android.jar
ABIS="${ABIS:-arm64-v8a x86_64}"
B=$HERE/build
mkdir -p $B

# Spinel's C for altospin and setupspin (the same for every ABI)
(cd $TOP/spinel && "$SPINEL" altospin.rb -c -o $B/altospin.c --force >/dev/null 2>&1)
(cd $TOP/spinel && "$SPINEL" setupspin.rb -c -o $B/setupspin.c --force >/dev/null 2>&1)

for ABI in $ABIS; do
  case $ABI in arm64-v8a) TRIPLE=aarch64-linux-android;; x86_64) TRIPLE=x86_64-linux-android;; esac
  NCC=$NDKB/${TRIPLE}24-clang
  O=$B/$ABI; mkdir -p $O/rt
  # SDL 2
  (mkdir -p $B/sdl && cd $B/sdl && $NDK/ndk-build NDK_PROJECT_PATH=. APP_BUILD_SCRIPT=$SDL/Android.mk \
    APP_ABI=$ABI APP_PLATFORM=android-24 APP_STL=c++_shared -j2 SDL2 >/dev/null)
  # Spinel's runtime. bionic before API 33 has no backtrace(): native/bt_shim gives empty ones.
  # sp_fiber: SP_MAIN_STACK_IN_PLACE runs the program on the thread's own stack, not on a stack of its own
  #   from mmap: from such a stack, SDL calling Java through JNI makes ART crash (android_main.c gives
  #   altospin a thread with a 64 MB stack instead). SP_NO_SIGNALS: no SIGSEGV handler for stack overflow
  #   (ART uses SIGSEGV itself).
  RT="sp_bigint sp_crypto sp_pack sp_time sp_core sp_net sp_system sp_gc sp_slab sp_alloc sp_dtoa sp_marshal
      sp_format sp_format_nf sp_string sp_inspect sp_poly_cold sp_array sp_str sp_str_cold sp_str_crypt sp_hash
      sp_proc sp_exc sp_re sp_random sp_fiber sp_sched sp_io sp_iobuffer sp_cold sp_enum_str sp_process
      sp_process_status sp_rtclass sp_dsend"
  for m in $RT; do
    EXTRA=; [ $m = sp_fiber ] && EXTRA="-DSP_NO_SIGNALS -DSP_MAIN_STACK_IN_PLACE"
    $NCC $EXTRA -c -fPIC -O2 -ffp-contract=off -ffunction-sections -fdata-sections -Wno-all -Wno-unknown-warning-option \
      -include native/bt_shim.h -I$SPN/lib -I$SPN/lib/regexp -I$SPN/lib/regexp/shim $SPN/lib/$m.c -o $O/rt/$m.o
  done
  for m in re_compile re_exec re_spinel re_utf8 unicase; do
    $NCC -c -fPIC -O2 -Wno-all -I$SPN/lib -I$SPN/lib/regexp -I$SPN/lib/regexp/shim $SPN/lib/regexp/$m.c -o $O/rt/$m.o
  done
  $NCC -c -fPIC -O2 native/bt_shim.c -o $O/rt/bt_shim.o
  rm -f $O/librt.a && $NDKB/llvm-ar rcs $O/librt.a $O/rt/*.o
  # altospin: main is renamed spinel_main; android_main.c's SDL_main calls it
  $NCC -c -fPIC -O2 -ffp-contract=off -Wno-all -Wno-unknown-warning-option -DSP_INT_OVERFLOW_MODE_RAISE \
    -Dmain=spinel_main -include native/bt_shim.h -Inative -I$SPN/lib -I$SPN/lib/regexp $B/altospin.c -o $O/altospin.o
  $NCC -c -fPIC -O2 -I$SDL/include native/android_main.c -o $O/android_main.o
  $NCC -shared -o $O/libmain.so $O/android_main.o $O/altospin.o $O/librt.a -L$B/sdl/obj/local/$ABI -lSDL2 -lm -llog \
    -landroid -Wl,--no-undefined
  # setupspin: a program (PIE), named lib*.so so that Android installs it with the libraries
  $NCC -c -fPIC -O2 -ffp-contract=off -Wno-all -Wno-unknown-warning-option -DSP_INT_OVERFLOW_MODE_RAISE \
    -include native/bt_shim.h -I$SPN/lib -I$SPN/lib/regexp $B/setupspin.c -o $O/setupspin.o
  $NCC -pie -o $O/libsetupspin.so $O/setupspin.o $O/librt.a -lm
done

# assets: the download list and altorb's files for the setup steps
rm -rf $B/assets && mkdir -p $B/assets/setup $B/assets/st72samples $B/assets/pygmalion/source
ruby -e 'require ARGV[0]
  ROM_FILES.each { |n, s| puts "rom ROM/#{n} #{s} #{RAW}#{ROM_DIR}#{n}" }
  DISKS.each { |n, s, base| puts "disk #{n} #{s} #{base}#{n}" }' $TOP/fetch_list.rb > $B/assets/fetch.txt
for f in BUILD.CM ABUILD.CM adisp-fix.diff shazamfix.sm shazamtweak.sm shazammenus.txt pygenv.txt pygfactorial.txt; do cp $TOP/setup/$f $B/assets/setup/; done
cp $TOP/pygmalion/source/muse-transcription.md $B/assets/pygmalion/source/
cp $TOP/st72samples/*.txt $B/assets/st72samples/
# the manuals (the menu's Manuals): docs/*.md with their pictures, android/readme as android_readme.txt,
#   the page that shows them and marked (third_party/marked, MIT licence), which turns Markdown into HTML
mkdir -p $B/assets/docs
cp $TOP/docs/*.md $B/assets/docs/ && cp -r $TOP/docs/img $B/assets/docs/
cp readme.txt $B/assets/docs/android_readme.txt && cp readme_ja.txt $B/assets/docs/android_readme_ja.txt
cp viewer.html $B/assets/ && cp third_party/marked/marked.min.js $B/assets/
cp NOTICES.txt $B/assets/docs/notices.txt        # the licences of what is in the app (the menu's Manuals)

# Java, resources, packing, signing
P=$B/pkg
rm -rf $P && mkdir -p $P/classes $P/java
cp $SDL/android-project/app/src/main/java/org/libsdl/app/*.java java/jp/sumim/altorb/*.java $P/java/
javac -nowarn -source 8 -target 8 -bootclasspath $AJ -classpath $AJ:$BT/core-lambda-stubs.jar -d $P/classes $P/java/*.java
(cd $P/classes && jar cf ../classes.jar .)
$BT/d8 --release --min-api 24 --lib $AJ --output $P $P/classes.jar
$BT/aapt2 compile --dir res -o $P/res.zip
$BT/aapt2 link -o $P/base.apk -I $AJ --manifest AndroidManifest.xml -A $B/assets $P/res.zip
for ABI in $ABIS; do
  case $ABI in arm64-v8a) TRIPLE=aarch64-linux-android;; x86_64) TRIPLE=x86_64-linux-android;; esac
  mkdir -p $P/lib/$ABI
  cp $B/$ABI/libmain.so $B/$ABI/libsetupspin.so $B/sdl/obj/local/$ABI/libSDL2.so \
     $NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/$TRIPLE/libc++_shared.so $P/lib/$ABI/
done
$NDKB/llvm-strip --strip-unneeded $P/lib/*/*.so
(cd $P && cp base.apk unsigned.apk && zip -q -0 unsigned.apk lib/*/*.so && zip -q unsigned.apk classes.dex \
  && $BT/zipalign -f -p 4 unsigned.apk aligned.apk)
if [ -n "$KEYSTORE" ]; then
  VER=$(sed -n 's/.*android:versionName="\([^"]*\)".*/\1/p' AndroidManifest.xml)
  OUT=$B/altorb-$VER.apk
  KEYSTORE_PASS=$KEYSTORE_PASS $BT/apksigner sign --ks "$KEYSTORE" --ks-key-alias "${KEY_ALIAS:-altospin}" \
    --ks-pass env:KEYSTORE_PASS --key-pass env:KEYSTORE_PASS --out $OUT $P/aligned.apk
else
  OUT=$B/altorb-debug.apk
  test -f $B/debug.keystore || keytool -genkeypair -keystore $B/debug.keystore -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" 2>/dev/null
  $BT/apksigner sign --ks $B/debug.keystore --ks-pass pass:android --key-pass pass:android --out $OUT $P/aligned.apk
fi
$BT/apksigner verify $OUT
ls -l $OUT
