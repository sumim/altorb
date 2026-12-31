# Android 版でマニュアルを読むとき

(English: [android.md](android.md))

マニュアル（[Smalltalk-72](st72_ja.md)、[SHAZAM](shazam_ja.md)、[Pygmalion](pygmalion_ja.md)、[Smalltalk-74](st74_ja.md)、[Smalltalk-76](st76_ja.md)、[Smalltalk-80](st80_ja.md)）は、
PC の altorb 向けに書いています。三つボタンのマウス、キーボード、ファンクションキー、コマンドラインを使う前提です。
altorb の Android 版（アプリ）では、次のように読み替えてください。アプリの入れ方と使い方は
[android/readme_ja.txt](../android/readme_ja.txt) にあります。

## 起動

ディスク（st72.dsk、shazam.dsk、pygmalion.dsk、st74fix.state、xmsmall.dsk44、st80.dsk44）は、アプリの setup が Documents/altorb に作ります。
マニュアルに `spinel/altospin xmsmall.dsk44 --cmd "resume xmsmall.boot"` のようなコマンドラインがあるところでは、
メニュー（右上のボタン）の **起動の設定 ...** でそのシステムを選びます。`--cmd`・`--state`・`--full-speed` などの
オプションは、そこの **書き換える ...** で 1 行に 1 つずつ書きます。

## 何で何をするか

| PC では | アプリでは |
|---|---|
| マウスを動かす | 画面のどこでも一本指でなぞる（タッチパッドと同じ） |
| 左・右・中ボタン（赤・黄・青） | タップ 1 回・2 回・3 回。または下の赤・黄・青のボタン（触れている間押す） |
| ボタンを押したまま動かす（ドラッグ、メニューから選ぶ） | 最後のタッチを離さずに動かす。触れて 0.3 秒動かさなければ赤、2・3 回目のタッチを押さえるか動かせば黄・青。または下の色のボタンを押さえたまま、別の指で動かす |
| キーボード（右端の三つの無刻印キーも） | 下の KEYS で Alto のキーボードを出す（無刻印キーは右端）。Bluetooth のキーボードも使える |
| PC の下矢印キー（LF。Smalltalk-72 の doit） | Alto のキーボードの LF |
| Alt+V（貼り付け） | PASTE |
| Alt+C / Alt+X（写し取り。Smalltalk-72 と SHAZAM） | COPY。一度押すと始まり、もう一度で止まる。写し取り中は光る |
| Smalltalk-76 の Alt+C（最後にコピー・カットした文字列） | COPY |
| F11（速さ） | SPEED。全速のときは光る |
| F12（alto.state） | SAVE。alto-日付-時刻.state に保存し、メニューの **保存した状態** から起動できる |
| ウインドウを閉じる | 戻るボタン、またはメニューの **終了**（PC と同じくディスクを書き戻す） |
| `--buttons alto` | アプリにはない（ボタンは色で呼ぶ） |

PC のキーで記号を打つ方法（Smalltalk-72 の $ を Ctrl+4 で打つ、など）は、Alto のキーボードでも同じです。
SHIFT と CTRL は、それだけ触れて離すと、次のキーまで押したままになります。

## ファイル

altofs.rb（PC とのファイルのやりとり）はスマートフォンでは動きません。Documents/altorb のディスクを PC に写して
altofs.rb を使い、写し戻してください。
