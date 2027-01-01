altorb の Android 版
===================

（英語版: readme.txt）

■ これは何か

  altorb を Android のアプリにしたものです。中で動くのは altospin（altorb を Spinel でコンパイルしたもの。
  spinel/ を参照）です。64 ビットの ARM の CPU を持つ
  スマートフォン向けです（arm64-v8a、Android 7 以降。エミュレーターや一部の Chromebook 向けに x86_64 も
  入っています）。試作版で、手で入れます（Google Play からではありません）。

  アプリには Xerox のファイルを入れていません。初めて起動したときに、Alto の ROM と元のディスクを
  （fetch.rb と同じところから）ダウンロードし、PC の setup/setup.rb と同じ手順で、altorb で動かすディスク
  （st72.dsk、shazam.dsk、pygmalion.dsk、st74fix.state、xmsmall.dsk44、st80.dsk44）を作ります。


■ ファイル

  すべて内部ストレージの Documents/altorb に置きます。ファイルアプリからも PC（USB）からも見えます。
    ROM/、ディスク         setup がダウンロードして作る（手で置いてもよい）
    args.txt              アプリを起動するときの引数（altospin のもの）。1 行に 1 つ
                          （例: xmsmall.dsk44 / --cmd / resume xmsmall.boot）。ここに書いたディスクや状態の
                          ファイルが無いときは、起動の前に尋ねます: Start another（作ったシステムのうち、
                          ファイルがそろっている最初のもので起動）、Set up disks ...（ディスクの準備）、Quit
    args_history.txt      これまで使った引数（メニューの Start with ...）
    alto-日付-時刻.state   SAVE で保存したもの（と .state.dsk）
    altorb.log            前回アプリが出したもの
  ファイルを読み書きする許可（Android 11 以降は「すべてのファイルへのアクセス」）を求めます。


■ 初めての起動（setup）

  setup の画面に六つのシステムが並びます。「Download and make the disks」で、要るものをダウンロードし
  （約 8 MB）、それぞれ SHA-256 を照合してから、手順を進めます（スマートフォンで 1〜2 分）。
  終わったら「altorb を開く」で Alto を開きます。作らなかったものは、メニューの Set up disks ... から
  この画面に戻って作れます。すでにあるディスクはそのまま残します。


■ 使い方

  タッチ
    一本指                指が動いた分だけカーソルが動く（タッチパッドと同じ）
    タップ 1・2・3 回      赤・黄・青のクリック（1 回と 2 回は、次のタップが来ないか 0.25 秒待つ）
    最後のタッチを離さない  そのボタンを押したまま。触れて 0.3 秒動かさなければ赤、2・3 回目のタッチを
                          押さえるか動かせば黄・青。指を動かせばドラッグ
    ボタンを押したままドラッグしている間は、二本目の指で持ち替えられる。どちらの指でもカーソルが動き、
                          一本目を離せば二本目でドラッグが続く
    二本指                広げて拡大、動かして表示の位置。二本指で 2 回タップすると画面に合う大きさに戻る
  下の帯
    赤・黄・青            触れている間押す（別の指で動かせば、ドラッグや同時押し）
    PASTE                 クリップボードの文字を打ち込む（Alt+V）
    COPY                  Smalltalk-72 と SHAZAM の写し取りを始める・止める（Alt+C / Alt+X）。写し取り中は
                          光る。Smalltalk-76 では、そこで最後にコピーまたはカットした文字列を写す
    FIT                   表示を画面に合わせ直す
    SAVE                  alto-日付-時刻.state に保存する
    SPEED                 実機の速さ・全速を切り替える（F11）。全速のときは光る
    KEYS                  Alto のキーボードを出す・しまう（SHIFT と CTRL は、それだけ触れて離すと次のキーまで
                          押したまま。LOCK は触れるたびに入れる・切る）
  右上のボタンでメニュー: 起動の設定 ...（args.txt、履歴、作ったシステム）、保存した状態、
  マニュアル（altorb のマニュアルとこの readme を図も込みで）、ディスクの準備 ...、
  Show in English / 日本語で表示（メニュー・setup の画面・マニュアルの言語。覚えておき、初めは端末の言語）、
  終了、このアプリについて。
  戻るボタンは終えるか尋ねます。終えるときと、アプリが裏に回るときに、ディスクを書き戻します。
  Bluetooth のキーボードとマウスは PC と同じように使えます。

  altorb のマニュアル（アプリではメニューの「マニュアル」）は PC 向けに書いています。マウス・キー・コマンドラインで
  することを、アプリでは何でするかは docs/android_ja.md（「マニュアル」の最初の項目）にあります。


■ 作り方

    sh android/build_apk.sh          → android/build/altorb-debug.apk

  リリースは、保守する人が持つリリース用の鍵で署名します（リポジトリには入れない。Android は、同じ鍵で
  署名した APK からしかアプリを更新しないため）:
    KEYSTORE=altospin-release.jks KEY_ALIAS=altospin KEYSTORE_PASS=... sh android/build_apk.sh
                                     → android/build/altorb-版.apk
  リリースのたびに AndroidManifest.xml の android:versionCode と android:versionName を上げます。

  Android の NDK と SDK、SDL 2 のソース、Spinel、JDK、ruby が要ります。使った版と、それぞれの場所の
  指定の仕方は build_apk.sh の頭にあります。

  何がどこにあるか:
    AndroidManifest.xml, res/        アプリ
    java/jp/sumim/altorb/            SetupActivity（setup。ランチャー）、AltoActivity（SDL の Activity に
                                     フォルダとメニューを足したもの）、RestartActivity（起動し直し）
    native/android_main.c            SDL_main: フォルダと args.txt を整えて、altospin をスレッドで動かす
    native/bt_shim.[ch]              Android 13 より前にない backtrace() の空の版
    viewer.html, third_party/marked/ マニュアルを見せるページと marked
    ../spinel/sdl_spin.rb            タッチ操作・帯・キーボード（#ifdef __ANDROID__ の中）
    ../spinel/setupspin.rb           setup を一つの Spinel のプログラムにしたもの。手順は ../setup/make.rb で、
                                     setup.rb も同じものを使うので、どちらも同じディスクを作る

  Spinel の実行時ライブラリーは、Android では SP_MAIN_STACK_IN_PLACE（と SP_NO_SIGNALS）でコンパイルします
  （build_apk.sh を参照）。また、一つのプロセスで二度は始められないので、altospin が終わったらプロセスごと
  終え、起動し直すときは新しいプロセスで始めます（RestartActivity）。


■ 許諾

  SDL 2（zlib ライセンス）。帯とキーボードの文字には X11 misc-fixed の 6x13B（パブリックドメイン）を
  使っています。マニュアルの表示には marked 4.3.0（MIT ライセンス。third_party/marked）を使っています。
  プログラムには Spinel の実行時ライブラリー（MIT ライセンス。mruby 由来の部分を含む。MIT ライセンス）を
  リンクしています。それぞれの許諾文の全文は NOTICES.txt にあり、アプリでも読めます（マニュアル > ライセンス、
  このアプリについて）。altorb そのものは、上のフォルダの LICENSE を見てください。
