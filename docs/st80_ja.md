# altorb で動かす Smalltalk-80（覚え書き）

この覚え書きは、setup が作る st80.dsk44 を altorb で動かす方法を説明します。st80.dsk44 には、1981 年 2 月版の Alto 用 Smalltalk-80 が入っています。対応したばかりで、確かめたのは最初の一歩だけです。そのため、Smalltalk-72 や Smalltalk-76 のような詳しい手引きではなく、短い覚え書きにしてあります。

> このマニュアルは PC の altorb 向けに書いています。altorb の Android 版（アプリ）では操作がいろいろと異なります（マウスはタッチ、キーは画面のボタン）。[Android 版でマニュアルを読むとき](android_ja.md) を見てください。

## これは何か

1983 年に公開される少し前の Smalltalk-80 で、Xerox PARC の中で Alto の上で動いていたものです。BYTE 誌 1981 年 8 月号で紹介されたシステムに近く、ブラウザー、`Processor`、`SystemTracer` を備えています。Smalltalk-76 の名残もあり、大域変数 `user`、代入の矢印 `←`、ディスクを表す `dp0` がそのまま使われています。

インタプリターは、制御 RAM に載せる 3K 語ほどのマイクロコードです。そのため、Alto II に 3K の制御 RAM のオプションが要ります。altorb は、このマイクロコードを載せるプログラム fillRam.run がディスクにあれば、そのオプションを持った機械として動きます。仕組みは readme_ja.txt の「3K の制御 RAM と Smalltalk-80」にあります。

ディスクは、GitHub にある Humberto Naves 氏の [alto_files](https://github.com/hsnaves/alto_files) の asprstlk.dsk です。disks/other/fixed にあり、ここには保存されていたディスクの傷を同氏が直したものが置かれています。動く Smalltalk-80 のディスクは、Diego Gomez Deck 氏に教えてもらいました。setup は、asprstlk.dsk の写しを Diablo 44 にして st80.dsk44 を作ります。イメージを保存する空きを作るためで、ほかは何も変えていません。

## 起動のしかた

```
ruby setup/setup.rb st80                    # 最初に一度: asprstlk.dsk を取ってきて st80.dsk44 を作る
spinel/altospin st80.dsk44 --cmd @load.cm@
```

`@load.cm@` は、ディスクにあるコマンドファイル load.cm を実行します。中身は `fillram;d80Load alto.im` です。

1. fillRam が、制御 RAM の 3 つのバンクにマイクロコードを書き込み、「Good Ram Load」と答えます。
2. d80Load が、イメージ alto.im を読み込んで動かします。

しばらくすると「'Hi Folks!'」とブラウザーが出ます。

Spinel でコンパイルした altospin を使ってください。Smalltalk-80 はほとんどの時間をマイクロコードの中で動き、altorb はそれをマイクロ命令一つずつ実行します。altospin は全速で毎秒 270〜360 フィールドほどで動きます（実機は 60）。CRuby は実機の 12 分の 1 ほどの速さで、起動するだけで 10 分ほどかかります。

![起動した直後の Smalltalk-80。ブラウザーで Kernel Classes を選んでいる](img/st80/browser.png)

*起動した直後。Smalltalk-80 は画面のうち 480 本の走査線を使い、Alto の縦長の画面の残りは黒いままです。*

## マウスとキーボード

ボタンの働きは、altorb の Smalltalk-76 と同じです。

| Alto のボタン | PC のマウス | 使い道 |
|---|---|---|
| 赤 | 左ボタン | 選ぶ（一覧の項目、テキスト） |
| 黄 | 右ボタン | 欄の中身に対するメニュー（again、copy、cut、paste、doit、compile、undo、cancel、align） |
| 青 | 中ボタン（Alt／Cmd を押しながら右クリックでも） | ウインドウそのものに対するメニュー（under、frame、close、print、printbits） |

メニューは、ボタンを押しているあいだだけ出ます。ボタンを放したときにマウスの下にある項目が実行されます。コードの欄に打ち込むときは、左ボタンでその欄をクリックしてから打ちます。

![UserView workspace の上で出した黄ボタンのメニュー](img/st80/menus.png)

*UserView workspace で出した黄ボタン（右ボタン）のメニュー。workspace には、使っていた人たちが残した dp0 filesMatching: '\*.st' のような式が並んでいます。*

## 保存と終わり方

- **保存は snapshot で。** 背景の黄ボタンのメニューで snapshot を選ぶか、`user snapshot` を doit します。Smalltalk-80 が、そのときの状態をディスクの Snapshot.im に書き出します。次にそこから始めるときは、ディスクにあるコマンドファイル snap.cm（中身は `fillram;D80Load snapshot.im`）を使います。

  ```
  spinel/altospin st80.dsk44 --cmd @snap.cm@
  ```

- **終わるときは窓を閉じる。** quit は使わないでください。quit は最後に、Alto の OS に戻るプリミティブ InLd:（75 番）を呼びます。d80Load はこのプリミティブを持っていないので、Swat を呼びます（「Trap (77400) at BREAK」で、AC0 が 113、つまり 75）。実機でも同じになるはずです。作業を残したいときは先に snapshot をしてから、altorb の窓を閉じてください。

## この版の特徴

- **左端からはみ出すメニューは黒く描かれます。** 起動した直後、ブラウザーの横で背景が見えているのは、画面の左端の細い灰色の帯だけです。そこで黄ボタンのメニューを開くと、メニューが左端からはみ出し、中が黒く塗られて、選んでいる項目の帯だけが見えます。ContrAlto でも同じになるので、この版の振る舞いです（マウスが相対的に動く palo では、その場所でメニューが開きません）。背景のメニューは、ブラウザーの下の灰色の部分や、ウインドウを脇へ動かして（青ボタンのメニューの frame）空けた背景で開いてください。

- 成り立つ比較は、true ではなく引数を返します。`1 < 2` と `1 = 1` は 2 と 1 を表示し、`2 < 1` は false を表示します。条件分岐は false 以外を真として扱うので、`1 < 2 ifTrue: [7] ifFalse: [9]` は 7 を返します。palo でも同じ答えになるので、この版の振る舞いです。

## 確かめたこと、まだのこと

- 確かめたこと: fillram と d80Load での起動、ブラウザー（マウスでクラスの分類を選ぶ）、黄と青のメニュー、コードの欄への入力、doit（`user snapshot` は a UserView と答える）、snapshot と Snapshot.im からの再開、エミュレーターの状態を .state に保存してそこから再開すること（CRuby と altospin の両方で）。
- まだ試していないこと: デバッガー、ファイルへの書き出しと読み込み、ブラウザー以外のシステムの大部分。
