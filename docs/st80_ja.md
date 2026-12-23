# altorb で動かす Smalltalk-80（覚え書き）

この覚え書きは、setup が作る st80.dsk44 を altorb で動かす方法を説明します。st80.dsk44 には、1981 年 2 月版の Alto 用 Smalltalk-80 が入っています。対応したばかりで、確かめたのは最初の一歩だけです。そのため、Smalltalk-72 や Smalltalk-76 のような詳しい手引きではなく、短い覚え書きにしてあります。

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

## 確かめたこと、まだのこと

- 確かめたこと: fillram と d80Load での起動、ブラウザー（マウスでクラスの分類を選ぶ）、黄と青のメニュー、コードの欄への入力、エミュレーターの状態を .state に保存してそこから再開すること（CRuby と altospin の両方で）。
- まだ試していないこと: doit で式を評価して結果を見ること、イメージの保存、Smalltalk-80 の終わらせ方、デバッガー。
