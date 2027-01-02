# Smalltalk-74 調査ノート

[Smalltalk-74 の手引き](st74_ja.md) を書くために調べたことを、根拠とともにすべて残す文書です。手引きは使う人に向けて内容を選んでいます。このノートには、手引きに入れなかったこと、確かでないことと、それをどう判断したかも書きます。

根拠は次の記号で示します。

| 記号 | 根拠 |
|---|---|
| [C] | ooze.sv のメモリーから取り出したクラスとメソッドのコード |
| [S] | ディスク（st76boot.dsk）に残っているソースなどのファイル |
| [M] | SMALLTALK-72 INSTRUCTION MANUAL（1976 年 3 月） |
| [X] | altorb で動かして確かめた結果 |
| [D] | sumim が Android の実機で確かめた結果 |
| [N] | Nova の機械語を逆アセンブルして読んだ結果 |
| [P] | ほかのシステムの当時の一次資料（Bravo、Gypsy、NLS のマニュアルやソース、Smalltalk-76 のソース）、当事者の回想 |
| [?] | 確かめていない。判断の理由を添える |

確かめていない事項の一覧は最後（10 節）にまとめてあります。

## 0 調べ方

### 0.1 コードの取り出し

Smalltalk-74 には、メソッドのコードを表示する仕組みが見つかりませんでした。そこで、Smalltalk-74 の中に小さなメソッドを足して、Smalltalk-74 自身に書き出させました。

- `class understands ☞cd ☞(⇑classdict)` を足すと、`X cd` でクラス X の変数の表が返る。
- メッセージの辞書は、変数の表と oop が 1 違いの隣のオブジェクト（変数の表の oop＋1）。peditor、menu、window、textframe、paragraph で確かめた [X]。
- oopspy.ft と同じプリミティブ `CODE 73`（`SUB 2` でオブジェクトの情報、`SUB 3` で生のフィールド）を menu のメソッドとして足した [S][X]：
  ```
  menu understands ☞info ☞(☞pt ← vector 6. pt[1] ← :. CODE 73 SUB 2. ⇑pt).
  menu understands ☞fld ☞(☞pt ← :. ☞i ← :. ⇑CODE 73 SUB 3).
  ```
  呼ぶときは `☞m ← menu 'a' 1` として、インスタンスに送る（クラスに送る `menu info peditor` はエラーになった）[X]。
- 生の oop をオブジェクトとして扱う：`☞w ← {nil}. w bitsinto 1 OOP`（後で `w bitsinto 1 0177777` で nil に戻す）。逆に `w bitsin 1` は w[1] の oop [X]。
- 書き出し：`☞f ← file 'x.'. f ← stringof X. f ← 13. f close` として、ディスクのファイルを外から読む。`f ← 数` はその文字コードの 1 字を書く（13 は改行）[X]。
- do it の中の変数は、その do it の中だけで生きている [X]。number、cursor、show、mdefs という大域の名前には値がない [X]。
- 新しく setup した状態では、`bitsinto` などがエラー（CODE 16）になることがあった。上の info と fld を足して一度保存した状態から始めると通った [X]。理由は調べていない [?]。

クラスの一覧は、ooze.sv の中のクラス本体がいつも同じ形（`000400 000004 T x y T+1 nil 小整数 小整数 名前 1 ハンドル`、T は変数の表）をしていることを使って探しました [X]。53 のクラスと、組み込みクラスの辞書を取り出しました。float の変数の表（04246）の取り出しは失敗しています。function クラスは 04220 です。

### 0.2 実験

実験は、setup が作る st74fix.state に上のメソッドを足した状態から、do it を一つずつ行って結果をファイルに書き出すか、画面を見て確かめました。Smalltalk-74 は OOZE の出し入れが多いとき、おおむね 1 秒に 700 フィールドほどしか進みません（CRuby の場合）。ひとつの do it にかかるのは十数秒です。

Smalltalk-72 や Smalltalk-74 の意味を Smalltalk-80 風に読まないこと、実験はマニュアルとコードにある言い回しをもとに組み立てること、結果はマニュアルの言葉で解釈することを守りました。8 節の取り下げた解釈は、これを守らなかったために誤ったものです。

## 1 言語

### 1.1 文字

- 記号は Smalltalk-72 と同じ文字（☞ ← ⇒ ⇑ ∢ ⦂ ⚿ ⒮ ≤ ≠ ¯）[C][S]。
- ファイルの中では ASCII と制御文字で表す：`"`=☞、`_`=←、`?`=⇒、`!`=⇑、`%`=∢、`@`=タートル、03=⦂、013（0x13）=⒮、0x0B=⚿、01=≤、0x0E=≠、0x15=¯、0x1A=≥ [C][S]。
- Smalltalk-74 のコードに出てくる、Smalltalk-72 に無かった文字 [C]：
  - 07 = ⌾：number の 07 のメソッドが `⇑point SELF :`。点を作る二項演算。
  - 05：point の 05 のメソッドが `⇑rectangle new SELF …`。点から長方形を作る二項演算。字形は確かめていない。
  - 0x12 = ≥：number の辞書で ≤ ≠ と並ぶプリミティブ。
  - 06 = ≡：compiler が使う。Smalltalk-76 の同一性（同じオブジェクトか）と読んだ [?]：compiler.ft のよく使うセレクターの表で ≡ が class の隣にあり、Smalltalk-76 の == にあたる位置のため。
  - 0x14：エラーのときに画面に出る入力の合図の字。0x1E も特別な字として現れる [C]。
- キー：← ☞ ⇒ ⇑ ∢ ⒮ タートルの打ち方は確かめた [X]。⦂ は Smalltalk-72 と同じ Ctrl+C（打鍵の道具では 03）で打つとエラーになり、打ち方は分かっていない [X][?]。
- 数：先頭 0 は 8 進 [M][X]。浮動小数点がある（float クラス、FLSDICT）[C]。
- `{…}` は要素を評価してベクトルを作る（`{nil nil}`、`{b bitsin 1 b bitsin 2}`）[S][M]。
- メソッドの中に説明の文をそのまま書いている例がある（`only recalculate date daily`、`**copy align**`）[S]。評価されない位置に置いた語の並びと読めるが、正確な規則は分からない [?]。手引きには入れていない。

### 1.2 Smalltalk-72 と同じ点（実験で確かめたもの）

| 式 | 結果 | 根拠 |
|---|---|---|
| `point understands ☞tst ☞(∢on ⇒ (⇑1) ⇑2)` のあと `p tst on` / `p tst` | 1 / 2 | [X] |
| `☞zork ← 9. p zork` | 9（受け取られない語は次の式になる） | [X] |
| zork に値がないとき `p zork` | No Val、`. . . p ⇒ zork` | [X][D] |
| `point understands ☞three ☞(⇑3)` のあと `p three + 4` | 7 | [X][M] |
| `3+4*2` | 11 | [X] |
| `3<4` / `3>4` | 3 / false | [X] |
| `repeat (…)` | 一度だけ評価される | [X] |
| `repeat do (…)` | 繰り返す | [X][C] |

- 繰り返しの do、done（done with）、again は iterator の辞書（ITRDICT）にある [C]。`repeat (…)` が繰り返さないのは、do が無いと (…) が受け取られず、次の式として一度評価されるためと読んだ（受け取られない語の素通りと同じ）[C][X]。
- Smalltalk-72 のマニュアルの「メッセージを受け取らないとき」の例 `(AREC 7)` → 7 と同じ振る舞いで、「そのメッセージは分からない」というエラーは無い [M][X]。

### 1.3 クラスの定義

- 形：`☞名前 ← class ((一時変数)(インスタンス変数)(クラス変数)(借りる名前)) (初期化コード) (セレクター (本体) …) ().` [S]
- 2 つ目の括弧が初期化コード、3 つ目がセレクターと本体の並び：`☞c ← class ((a)(n)(k)()) (☞n ← :) (get (⇑n) twice (⇑n*2)) ().` で `c 5` の get → 5、twice → 10 [X]。
- ソースの例：clocksource は `class ((nsecs d t)(day date)(two16)()) (…) (firsttime (⇑false) closed (⇑false) wakeup (∢in.) sleep () show () close () replace (:)) ()`。menu は空の括弧で作ってから `menuinitcode ← ☞(…)`、`menu understands ☞bug ☞(…)` で足す [S]。
- `menuinitcode` はソースでは一語だが、打ち込むときは `menu initcode` と二語で通った [S][X]。
- 変数の番号：一時変数 0〜、インスタンス変数 32〜、クラス変数 64〜 [C]。
- `c evals (☞k ← 42)` でクラス変数 k に入る [X]。`peditor evals (☞editmenu ← …)` も同じ使い方 [S]。
- `class understands ☞bind` は「handy for adding class vars」と注記された Ted Kaehler の拡張（クラス変数を後から足す）[S][C]。試していない。
- クラスに括弧の式を送る（`figline (☞statichain ← figwindow itself.)`）と、そのクラスの文脈で評価されるように読める（evals と同じ働き）[S][?]：実験はしていない。
- **4 つ目の括弧（借りる名前）**：table の classinit で番号 511 として登録される。組み込みの disp や filepart と同じ番号 [C]。figures.ft の図形のクラスは 4 つ目に `allobjects origin` を書き、定義のあとに静的な鎖（statichain）を figwindow にしている [S]。ここから、511 は「自分の変数ではなく、静的な鎖の先の文脈で名前を探す」印と判断した [?]：
  - 根拠は、figwindow が allobjects と origin を持つこと、図形のクラスのメソッドがこれらを自分の変数のように使うこと、function にも fstatichain があること。
  - 実験で確かめていない理由：静的な鎖を持つクラスを作り、別のクラスの変数が見えるかを試す必要があるが、statichain の設定の仕方（`itself` の意味を含めて）が確かでない。
- **最後の ()**：どのソースでも空で、意味は分からない [?]。

### 1.4 メッセージの辞書

- 辞書の形：`[大きさ（小整数）, 名前のベクトル, メソッドのベクトル]` [X]。
- どのクラスにも is と Sfordbug が入る [C]。`p is ?` → point、`p is point` → true [X]。
- ⒮ を持つのは class、arec、table と、textwindow、rectangle、paragraph など自分で定義したクラスだけ [C]。rectangle の `r⒮origin` → point 1 2、`r⒮origin ← point 5 6` で代入 [X]。point は ⒮ を持たず、`p⒮x` は No Val [X]。point は代わりに field（Ivars）を持つ [C]。
- ⒮ のメソッドの本体（class と arec で同じ）：`(☞a ← ⦂. ∢← ⇒ (⇑a ← :) ⇑a eval)`。次の語をそのまま取り、← が続けば代入、でなければその語を受け手の文脈で評価する [C]。
- 組み込みクラスの辞書は固定の oop にある [C][X]：

| oop | 辞書 | 機械語での名前 |
|---|---|---|
| 04200 | class | CLSDICT |
| 04201 | arec | ARDICT |
| 04202 | number | NUMDICT |
| 04203 | 浮動小数点の演算 | LOGFNS |
| 04204 | atom | ATOMDICT |
| 04205 | vector | VECDICT |
| 04206 | string | STNGDICT |
| 04207 | （不明） | FLSDICT |
| 04210 | table | TABDICT |
| 04211 | iterator | ITRDICT |

  - 04207 の中身は取り出したが、どのクラスのものか判断できなかった [?]。名前の FLSDICT からは float のものと思えるが、04203 が浮動小数点の演算を持っているので、確かでない。
  - smalltalk.syms の CLSDICT〜ITRDICT の番地には 4200〜4211 が入っている。この番地は PMBASE＋120 から後の、OOZE のポインターの表の場所で、それ以上は読んでいない [N][?]。
- メソッドのベクトルの 0401〜0430 はプリミティブ（機械語）を指す [X]。
- ARDICT の中身：Nextval 0404、Nextok 0405、Nextpeek 0406、Peek 0407、evaluate 0410、Return 0411、⒮ 04631、is 04660、Sfordbug 04602 [X]。
- 組み込みクラスの主なメッセージ [C]：
  - number：+ - * / < > = ≤ ≠ ≥ & mod min max eval print base8 extract inject ipow | \ ⌾ stclass
  - atom：eval nfeval ← chars print swap iskeyword isuneval isinfix passeval =
  - vector：[ length + map find sprint print bitsin bitsinto
  - string：[ length + = atomize asAtom asVector hash asBytes word runcat print
  - table：enter lookup lookupi enteri has names merge invert delete with rehash classinit vecinit field print stclass
  - 手引きには一部だけ載せた。
- atom に nfeval を送ると、関数の名前の atom の場合は関数が呼ばれてしまう [X]。

### 1.5 起動記録（arec）

- インスタンス変数：extra resume tempext temp0 temp1 temp2 temp3 arinst ardictionary code pc max flag caller global message [C]。
- `(AREC is arec)` → true、`(arec is class)` → true、`arec print` → arec [X]。
- `point understands ☞who ☞(⇑AREC⒮arinst)` で `eq p who p` → true。`point understands ☞cal ☞(⇑AREC⒮caller)` で `(p cal) is ?` → arec [X]。
- `AREC caller`（⒮ なし）は No Val：caller は ⒮ を通さないと読めない [X]。GLOB、MESS も試したが arec ではなかった [X]。
- 機械語でのメッセージの受け手 [N]：ARDICT のプリミティブに対応する名前 AREV ARNV ARNT ARNP ARPK AREVT ARRT が smalltalk.syms にある。atom には ATEV ATNFEV ATGT ATNV ATNT ATNP ATPK がある。
  - Nextval＝:（NV）、Nextok＝⦂（NT）、Return＝⇑（RT）、Nextpeek と Peek が ⚿ と ∢ のどちらか（NP と PK）と読んだ [?]。どちらがどちらかは確かめていない：⦂ が打てないのと同じく、⚿ を打って試す方法が分かっていない。
  - atom にも同じ組（NV NT NP PK）があるのは、Smalltalk-72 のように atom が値を読み取る仕組みを残しているためと思われる [?]。
- Alan Kay が Smalltalk-74 について書いた「本物のメッセンジャーのオブジェクト」は、メッセージを読み取る働きが起動記録のメッセージ（Nextval など）になったことを指す、と判断した [?]：Kay の文は短く、これ以上の裏付けはない。
- Scheduler：`CurrentProcess suspend AREC⒮caller. … AREC⒮caller ← CurrentProcess resume` [C]。
- stackclimber：`arec ← arec⒮caller`、`arec⒮code`、`arec⒮pc`、`arec⒮max` で呼び出しをたどり、`apply ⦂ to ☞(eval) in (arec⒮flag = 0 ⇒ (arec) arec⒮global)` で評価する [C]。flag が 0 でないときは global の文脈で評価する。flag の意味そのものは分からない [?]。
- 機械語の側では、Smalltalk-72 と同じく起動記録はメモリーの上の方から下へ伸びるスタックに置かれるのか、OOZE のオブジェクトになっているのかは調べていない [?]。

### 1.6 関数

- `☞g ← function (x) (☞x ← :. ⇑x*x)` で `g 5` → 25 [X]。
- インスタンス変数：fcode fdict ftempsize fstatichain fvars [C]。
- ソースで関数として書かれているもの：daretomake、makerun、scannum、decompile、hashfindornil など [S]。

### 1.7 大域の文脈

- do it は TOPLEVEL で評価する（peditor の docommand が `apply t to ☞(eval) in TOPLEVEL`）[C]。TOPLEVEL は arec [X]。
- `apply x to ☞(…) in GLOB` という言い回しがある（atom の swap、textwindow の read、FIRST.FT）[C][S]。GLOB を「今の大域の文脈」と読んだ [?]。Smalltalk-72 の ALLDEFS にも同じ言い回しがある。

## 2 処理系

### 2.1 ウインドウ

- マウスのボタンはコードで button 4 が赤（左）、1 が黄、2 が青 [C]。
- ウインドウの順番の回り方：firsttime（偽を返すと次のウインドウへ）、eachtime（偽で抜ける）、lasttime [C]。
- textwindow の左の縦の帯（filepart、fileseg のインスタンス）でスクロールする。帯は灰色で、白い棒が全体の中の表示位置と長さを示す（fileseg の show）。RED で先へ、BLUE で戻り、YELLOW で位置に比例した所へ跳ぶ [C]。試していない。
- 青のメニューの move close read backup restore は画面で確かめた [X]。read は `apply filepart to ☞(filin) in GLOB` [C]。
- メニューは、最後に実行した項目がマウスの下に来て選ばれた状態で開く。そのまま放すと同じコマンドになる [X]。項目の間は 14 ドット [X]：実験でメニューを自動で操作するために測ったもので、手引きには入れない。
- sched の中身（並び順、q5p の状態）：`TXWWTTPPTWWWTTXWTWPTTWWWWWWWWWTWWW`（T = textwindow、W = window、P = picwindow、X = そのほか。時計はそのほかに入る）[X]。
- reveal を持つのは window（`reveal :: (contents reveal)`）と peditor（`reveal :: (pdisp show)`）だけで、textwindow は持たない [C]。command.central には `window understands ☞reveal ☞(contents reveal)`、`peditor understands ☞reveal ☞(pdisp show)`、`sched map ☞(each reveal)` の行も残っていて、1977 年にこの定義を足して使った跡と読める [S][?]。
- そのため `sched map ☞(each is window ⇒ (each reveal))` は、window（記事の段、小切手の文字）だけを描く。showcheck も同じ式で、記事の sawin1〜3 を除いて描く [S]。`@ erase` のあとにこの行を do it しても、テキストのウインドウは戻らない [D]。
- `@ erase. showsa showcheck` のあと、command.central、notes、時計の中を RED でクリックすると、それぞれ描き直される（textwindow の firsttime が wakeup を送る）[X]。マウスを動かすだけでは描き直されなかった [X]。
- `sched map ☞((each is textwindow) ⇒ (each wakeup))` は、textwindow をすべて描き直すが、ふだん見えていない小さなウインドウ（line.ft、userfont.ft、window.ft など）も sched の順に描き、途中で「I may be in an infinite loop. Many instances of class point were created. Say done! to continue.」と出た [X]。画面を戻す方法としては勧めない。

### 2.2 編集

- 語の選択：selecting は、今の選択が長さ 0（loc1 = loc2）で、クリックした位置がその挿入点と同じとき、前後に語の字（tokenish：英字、数字、0x15 の ¯、.）が続く範囲に広げる [C]。2 回のクリックを時間ではなく位置で見分けている。以前のメモでは語の字に ⦂ を含めていたが、0x15 は ¯ で、⦂（03）は含まれない。
- 挿入点は長さ 0 の選択（loc1 = loc2）。selection は `buf [loc1 + 1 to loc2]`、replace は選択を置き換える [C]。
- Smalltalk-72 のマニュアルの例「A Sample Text Editor」は、挿入だけで挿入・追加・置き換え・削除ができるとし、loc1、loc2、p1、p2、buf、pdisp という同じ名前の変数を使い、最初は `loc1 ← loc2 ← buf length`（長さ 0 の選択）にしている。語を選ぶ操作は無い [M]。peditor はこの例の子孫と判断した [?]：変数の名前と作りが一致するため。
- 歴史との関係：Gypsy（Tesler と Mott、1975 年初め）は Mott の発案でダブルクリックによる語の選択を入れていた（Tesler 2012）。Gypsy のソース（GYPSYSOURCES.DM、1975 年 10 月、GSELECT.SR の chardes）は、ボタンを放したあと `elapsed(250, …)` の間、同じボタンが押されるのを待ち、押されれば語の選択（worddes）に移る。時間で見分けていて、位置は見ていない [P]。1978 年の "Gypsy Operator's Handbook" は「半秒以内に 2 回」と書く。Alto の時計（430 番地）の刻みから実際の時間は確かめていない [?]。Smalltalk-74 の位置で見分ける方法は、これとは別のやり方。どちらが先かは分からない [?]。
- Bravo（B. W. Lampson, "Bravo Manual", 1976 年 2 月 11 日）は、本文で RED が 1 字、YELLOW が 1 語を選び、下のボタン（この版では GREEN）で広げる。ダブルクリックは使わない。1974〜75 年の Bravo の資料は見つかっていない [?]。
- Ingalls 2020 は、Smalltalk-74 のテキストのウインドウがマウスでの選択と WYSIWYG の編集を備えていたと書く（4.3 節）。ダブルクリックや Gypsy には、Smalltalk-76 の節も含めて触れていない。「Smalltalk はダブルクリックなどを Gypsy から Smalltalk-76 で取り入れた」という言い方は一次資料で確かめられず、根拠にしない [?]。
- Smalltalk-76 からの逆移植ではないと考える間接的な根拠（sumim の観察）：スクロールの操作が違う。Smalltalk-74 の textwindow の左の縦の帯（fileseg）は、RED でマウスの高さに応じた行数だけ先へ（`textpart scrolln my`）、BLUE で同じだけ戻り、YELLOW で帯の中の位置に比例した所へ跳ぶ [C]。Bravo のマニュアル（1976 年 2 月 11 日）のスクロールバーも、RED でカーソルの行を上端へ、下のボタンで上端の行をカーソルの位置へ、YELLOW で文書全体の中の位置へ（thumb）で、割り当てが同じ。1976 年 9 月の改訂版で下のボタンの名前が GREEN から BLUE に変わり、位置を示す矢印（bookmark）が加わる。Smalltalk-76 のスクロール（Smalltalk.Sources.5.5k の ScrollBar の eachtime）は、バーの左半分で RED を押すと戻り（scrollUp に負の量）、右半分で進み、位置の四角も RED でつかむ（slide:）。RED だけで完結している [P]。
- NLS（SRI-ARC の資料、1970 年 7 月の最終報告、1972 年 6 月の DNLS Preliminary Reference Guide、1976 年 2 月の DNLS Course Outline、1977 年 4 月の NLS User Training Guide）には、スクロールバーもボタンでのスクロールもない。文書を長い巻物に見立て、Jump コマンドで右ボタンで指した文を画面の上端に移す。マウスのボタンは右が確定（CA）、中が取り消し（CD）、左が 1 字戻し。
- Gypsy のソースでは、マウスでのスクロールが外され（`roll(cmdcode) = 0 // was mouse scroller`。外された版は、ウインドウの上半分か下半分かで上下を決めていた）、キーセットの和音で 1 行、速い送り（3 行または 6 行）をする。画面の上端の帯の横位置で文書全体の中の位置へ跳ぶ（flyto）。語の選択もスクロールも、Smalltalk-74 は Smalltalk-76 と別の流儀でできている、という見方になる。Smalltalk-76 が 2 回のクリックを時間と位置のどちらで見分けるかは確かめていない [?]。
- Kay は、自分の段落エディターが完全にモードのないもので、それが「in the air」だったと書いている（Kay 1993）。Kay は "User Interface: A Personal View"（Laurel 編、1990）で、週末に Smalltalk で書いた段落エディター（幅 0 の選択が挿入、幅 0 の文字列での置き換えが削除）を Tesler に見せたところ、同じ考えがすでに Gypsy で動いていて逆に見せられた、Tesler は Peter Deutsch の示唆で作った、と回想している。原本（pp. 191–207）の p. 198 で確かめた [P]。Kay は「何人かが同時にこの解決にたどり着いた」と書いていて、独立に同じ考えに至ったことの当事者による証言になる。Kay の段落エディターは、初心者の大人のために週末に書いた「見本（sample）」で、Smalltalk-72 のマニュアルの「A Sample Text Editor」と呼び名も目的も合う。同じものである可能性は高いが、手引きにとって重要ではないので、これ以上は追わない。
- BS、DEL、ESC の働き：typing のコードから [C]。ESC で今打った分が選ばれることは確かめた [X]。
- undo は Scrap と Deletion（消したもの）を入れ替える [C]。そのため do it のあと paste でも undo でも、選んだ式が結果に置き換わる [X]。
- do it で選んだ範囲が 100 字を超えると、読む間は画面の表示を止める（dsoff / dson）[C]。
- 括弧の対応を調べる parenck がある [C]。操作は確かめていない [?]。
- 書体：paragraph のとき、Ctrl＋キーで選んだ範囲の書体を変える（ctlchars と runvals の表、checklooks）[C]。userpeditor.ft の注記では Ctrl+B 太字、Ctrl+I 斜体、Ctrl+0〜9 フォント [S]。確かめていない [?]。

### 2.3 エラーの窓

- 表示は止まった位置の前 6 語、後 5 語 [C]。
- dispframe の read が受け付けるキー [C]：BS（1 字）、Ctrl+W（23、1 語）、Ctrl+X（24、1 行）、Ctrl+B（2、前の入力）、036（評価）、Ctrl+D（4、抜ける。表示は `(done)`）。
- 036 は Alto のキーボードの LF キー。画面には太字の ! として出る [D]。altorb で自動で打つときは、打鍵の道具の文字列に改行 "\n" を書く（"！" や 0x1E は落ちる）[X]。
- 確かめた例 [X][D]：
  - `☞p ← point 3 4. p zork` → No Val、`. . . ← point 3 4 . p ⇒ zork`。
  - `3+4` LF → 7。`S is?` → stackclimber。
  - メソッド bad（`☞q ← 5. ⇑q + zork`）で `S evals q` → 5、`S caller` → `. . . ← 5 . ⇑ q + ⇒ zork`、`S evals p` → point 3 4。
  - 最初のエラーで `S caller` → `. . . : . () () () CODE ⇒ 5`。エラーの中でエラーを起こすと `S caller` → `. . . cr read ⇒ eval print`。
  - Ctrl+D で抜けると表示が消えてウインドウが描き直される。
- `S caller noprint`、`S display`、呼び手が無いときの `no caller` はコードから [C]。試していない。

### 2.4 ファイル

- `file 'x.'`、`f ← 文字列`、`f ← 数`、`f close` は確かめた [X]。
- `file 'x.' old` と `f intostring` は file クラスのコードにあるが、試していない [C][?]。
- filin：`'x.ft' filin` のようにファイル名に送ると読めるのかは確かめていない [?]。textwindow の read は filepart に filin を送る [C]。

## 3 アプリケーション

### 3.1 記事と小切手

- command.central の `@ erase. showsa showcheck` で描き直せる [S][X]。記事は paragraph と altostyle と textframe、小切手は図形と書体 [C]。

### 3.2 picwindow

- `sched ← picwindow 'test.pic'` で、黄のクリックの位置に 400×250 のウインドウができる [X]。
- メニューの中身は userpics.ft とコードから [S][C]。出るときに変更があれば保存する（lasttime の backup）[C]。試していない [?]。

### 3.3 図形

- 図形のクラス：figline figbox figtext figcircle figarc figdraw figcut figpaste figarea figbug、まとめる obset [S][C]。
- figwindow の eachtime：黄で種類を選び赤で描く。青のメニューに保存（title.fig.）と filin [C]。
- figwindow の作り方が分からず、動かしていない [?]。ディスクには coreuse.fig と oozedata.fig があるので、図形を保存したファイルの例はある [S]。

### 3.4 fontwindow

- 使い方は userfont.ft の注記から [S]。Ctrl+E（5）で対話（ev）に入るのはコードから [C]。新しいフォントを作る makefont もある [S]。動かしていない [?]。

### 3.5 時計

- OS の時計（0572〜0573 番地）を読む。日付は 1 日 1 回だけ計算し直す [C]。年は 1977 年を決め打ちしていて、ほかの年では「Date not set」と出す [S][X]。
- altorb の `--clock-year 1977` と、Executive の SetTime（`01/01/77,1234`、空白で入力が終わる）は確かめた [X]。

### 3.6 音

- command.central に organ.check、Clarinet.timbre、Brass.timbre の行があり、ディスクに clarinet.tim と brass.tim がある [S]。音を扱うクラスは取り出したクラスの一覧に無く、動かせるかは分からない [?]。手引きには入れていない。

### 3.7 ディスクに無いソース

- LINE.CM が並べるファイル（usertextwindow.ft、userparagraph.ft、userinit.ft、usersetup.ft、userbutton.ft、movie.ft、tiles.ft、press.ft など）の多くはディスクに無い [S]。これらのクラスのコードは ooze.sv のメモリーにしか残っていない。手引きの textwindow や paragraph の説明は、取り出したコードによる。

## 4 Smalltalk-76 への準備

- compiler.cm が開くファイル：genclass.ft comext.ft compiler.ft bootstrap.st bootstrap2.st test.st compiler.output launch.ft simulate.ft vmemdebug.ft [S]。
- genclass.ft のクラス：genClass genVariableLengthClass genSymbolTable genMessageDict genContext genObjectReference genCoreLocs genUserView genDispframe [S][C]。
- bootstrap.st は、読み込みと compiler とファイルは bootstrap2.st、利用者のインターフェースは userface.st、最初に要るオブジェクトは launch.ft で作ると書いている [S]。
- `Object understands: '…'` は、コンパイルのほかに notes へ writemethod を足す [S]。
- インスタンス変数を返すだけのメソッドが primitive: 40 になるのは compiler の qcodeck [C]。
- メソッドの見出し 6 バイト（`0 0 3 1 1 6` の例）：0、primitive の番号、一時変数とスタックの大きさ、引数の数、一時変数の数、6＋2×リテラルの数 [C][X]。手引きでは読みやすさのため細部を省いた。
- バイトコードの表の細部 [S]：
  - 120〜127 の定数は -1 0 1 2 10 nil false true の順。
  - 132 end、133 cur（thisContext）、134 super。
  - 144〜151 jmp1〜8、152〜159 bfp1〜8（偽なら飛ぶ）、160〜167 jmp、168〜175 bfp（2 バイト）。
  - 176〜207 のセレクター：+ - < > ≤ ≥ = ≠ * / \ | min: max: land: lor: [ ]← next next← length ≡ class and: or: new new: to: oneToMeAsStream asStream。
- 実行する仕組みが無いことの根拠 [S][N][X]：
  - simulate.ft は 0 バイト。
  - genContext は形（変数）だけで、実行するメソッドを持たない。
  - smalltalk.syms の名前は、Smalltalk-72 と同じくトークンを読むインタープリター（.EVAL .GTOK .NEXT .PEEK .FECH ARNV など）、OOZE（OOZMAN LOK ULOK SLOK PURGE FAULT OBJIN OBJOUT ほか）、BitBlt（BBLT）、書体（SETFONT DOBOLD DOITALIC ほか）で、バイトコードを読む部分は見当たらない。
  - altorb の上で Smalltalk-74 は RAM のマイクロコードを使わない。
- test.st と vmemdebug.ft は中身を読んでいない [?]。

## 5 内部の表現

- 小整数は oop 0174000〜0177777 で、値は oop−0176000。nil は 0177777 [X]。
- atom の oop は 0170000＋バケット×64＋番号。`w bitsinto 1 OOP. w[1] chars` で名前が読める。1374 の atom を読んだ（バケット 1 3 4 5 7 12 13 17 は無いかエラー）[X]。picwindow のように 0170000 より下の oop を持つ名前もある [X]。
- クラスの本体の例（peditor）：`[000400 000004 変数の表, ?, ?, 辞書, nil, 9, 5, 名前の atom, 1, ハンドル 022037, nil]`。`peditor` を評価すると得られるのはハンドル 022037 [X]。? の 2 語の意味は分からない [?]。
- `CODE 73 SUB 2` の結果：`[oop, nil, nil, pm0, pm1, 参照数]` [X]。
- OOZE の記録のフィールドの符号（大きさ×16＋位置）：oop の PCL 151（7 から 9 ビット）、PIN 112。pm0 の RCI 136、CPT 22、BSC 21、ISC 80。pm1 の ZN 128、ZHB 136。ROT の IMD 18、DTY 17、OTP 16、RCT 68、HKR 91、RPC 56 [X]（oopspy.ft の書き方による）。
- fld を atom や正しくない oop に使うと Swat（FAULT+41）に落ちる [X]。
- OOZE の番地の読み替え（oop から番地）はサブルーチン 010710 で、AC0 に oop、AC3 に番兵 0177000 を入れて呼ぶ [N]。これを外から呼んで読むと、fld と同じ値になった [X]。

## 6 ULOK+11

手引きの付録 B の詳細です。

- 番地（ooze.sv をメモリーに入れたときのもの）[N]：LOK 010672、ULOK 011030（ULOK+11 = 011041 に SwatTrap）、oop から番地へのサブルーチン 010710、SLOK 011130（ロックの表の挿入整列）、PURGE 012444（SLOK の呼び出し 012747、ブロックの走査 013011〜、ROT の書き戻し 013141）、FAULT 010026、OBJOUT 011205、RELEASE 033246、ILOK 041063、IULOK 041077。
- ロックの表：先頭へのポインター mem[1233] = 011066（011066 は 0 の番兵で、探すのは次から）、大きさ mem[011064] = 037、末尾へのポインター mem[011065]、空きは 177777。中身はメモリーの番地 [N]。
  - LOK は末尾に足す（満杯や二重のロックで SwatTrap）。ULOK は oop を番地にして順に探し、見つかった所に最後の項目を移す [N]。
  - RELEASE は mem[206] のブロックのフィールド 38、39、41（インタープリターが直接持つメソッドや受け手など）のロックを外す。ロックするのは 033512（39）、033537（38）、036320（41）[N]。
- 原因：PURGE の詰め直しは、番地の順に並べたロックの表を指す lp（mem[013065]）を、ブロックの番地と一致したときだけ進める。ロックの表に、どのブロックの先頭でもない 105543（0560 語のブロック 105433 の途中）が入っていると lp が止まり、以後のロックしたブロックが動かされる [N][X]。
  - 105543 は ooze.sv を再開した直後からロックの表にあり、それを指す ROT の語は無い [X]。いつ、なぜ入ったのかは分からない [?]。
  - 最初は 012740 の書き込みを「ロックしたオブジェクトを解放している」と読んだが誤りだった。そこはブロックの見出しと ROT への戻りのポインターを詰め直しの前に入れ替える処理で、013141 が新しい番地を書き戻す。つまりロックしたブロックが動かされていた [N]。
- 直し（013022〜013031 の 8 語、5 語を書き換え）[N]：
  ```
  元   030440 034442 021400 142415 000404 151400 142414 000442
  新   030440 034442 021400 151400 112433 000444 111000 000401
       LDA 2,013062 / LDA 3,013065 / LDA 0,0,3 / INC 2,2 /
       SUBZ# 0,2,SNC / JMP 013073 / MOV 0,2 / JMP 013032
  ```
  [lp] ≤ ブロック＋1 ならそのブロックを残して lp を進める。古い項目は余計に 1 つのブロックを残すだけで済む。
- 確かめたこと [X]：
  - 再現の手順（足し算とタートルのあとの状態から記事と小切手）が、直す前は ULOK+11 で止まり、直したあとは止まらない。
  - 直した setup の状態で、足し算、タートル、記事を混ぜた 9 通りが止まらない（直す前もこの 9 通りは止まらなかった。止まるのは上の再現の手順だけだった）。
  - CRuby の setup と Spinel の setupspin の st74fix.state（.dsk）は同じバイト列になる。
- 1977 年にも同じ所で止まっていた：Executive から Swat を起こすと、Swat.22（1976 年 12 月 20 日版）が以前の記録として「Break at ULOK+11」と、そこで ^K を打った跡を表示する [X]。

## 7 1977 年の使用の跡

- Swat の記録（6 節と同じ画面）には、ULOK+11 のほかに Interrupt at ARRT+101、Break at SETFONT+55（そこでメモリーを調べた跡）、Interrupt at DOTEXTSCAN+36、Interrupt at ARNV+11、Break at FAULT+41、Break at ODCLEAR+45 が残っている [X]。どれもインタープリター（ARRT、ARNV）、書体（SETFONT、DOTEXTSCAN）、OOZE（FAULT、ODCLEAR）の中。
- イメージの中に、エラーの窓で打った跡として `Stack evals i`、`S caller`、escape と 036 が残っている [C]。今の状態では Stack に値が無い（No Val）[D]。当時は Stack という名前で stackclimber を持っていたと思われる [?]。
- 保存された画面の日付は 1977 年 10 月 6 日 [X]。

## 8 取り下げた解釈

- **`(AREC zz)` → zz の値**：起動記録が名前を評価していると読んだが、`(AREC 7)` → 7、`(arec zz)` → 5 で、受け取られない語の素通りだった。文書から削除した [X]。
- **`⇑AREC` で起動記録を返す実験**：`☞r ← m ar` として返った値を調べたが、⇑ の値は呼び手の残りのメッセージを読む [M] ので、r に起動記録が入ったことの証明にならない。取り下げた。
- **`p is string`**：結果を確かめないまま手引きの草稿に書いていたので削った。
- **ULOK+11 の原因の最初の読み**（6 節）。
- **「`sched map ☞(each is window ⇒ (each reveal))` でウインドウを全部出し直せる」**：command.central にある行の見かけから手引きの初版に書いたが、reveal を受け取るのは window だけで、テキストのウインドウは描かれない（2.1）。確かめ直して手引きを直した。
- **語の字に ⦂ を含めたこと**：tokenish の 21（0x15）は ¯ だった（2.2）。

## 9 手引きに入れなかったものと理由

| 内容 | この文書 | 理由 |
|---|---|---|
| コードの取り出し方、プリミティブ CODE 73 | 0 節 | 使う人の操作ではない |
| 文字の内部の符号、0x14 と 0x1E | 1.1 | 読む人には要らない |
| メソッドの中の説明文の規則 | 1.1 | 規則が分からない |
| 辞書の形と固定の oop、ARDICT の中身 | 1.4 | 内部の話 |
| 組み込みクラスのメッセージの全部 | 1.4 | 手引きは主なものだけ |
| 機械語の受け手の名前（ARNV など） | 1.5 | 内部の話。手引きには対応の読みだけ載せた |
| TOPLEVEL と GLOB | 1.7 | TOPLEVEL だけ載せた。GLOB は確かでない |
| 語の字の規則、dsoff、parenck、filepart | 2.1、2.2 | 細かい。parenck と filepart は試していない |
| sched の中身、reveal の定義、textwindow の wakeup | 2.1 | 内部の話。手引きには画面の戻し方だけ載せた |
| メニューの項目の間隔（14 ドット） | 2.1 | 自動で操作するための値で、使う人には要らない |
| `S caller noprint` などの未確認の結果 | 2.3 | 載せたが、試していないことはここに書いた |
| 音 | 3.6 | 動かせるか分からない |
| ディスクに無いソース | 3.7 | 背景の話 |
| 見出しの細部、バイトコードの表の細部 | 4 節 | 手引きは要点だけ |
| 小整数、atom、OOZE のフィールド | 5 節 | 内部の話 |
| ULOK+11 の番地と命令 | 6 節 | 手引きは原因と直しの要点だけ。命令は setup/make.rb の ST74_PATCH にもある |
| 1977 年の使用の跡 | 7 節 | 背景の話 |

## 10 確かめていない事項

| 事項 | 節 | 確かめ方の案 |
|---|---|---|
| ⦂ の打ち方 | 1.1 | 実機でキーを順に試す。⦂ を含む式は、ソースのファイルを開いて貼り付ける手もある |
| ⚿ と ∢ の、Nextpeek と Peek への対応 | 1.5 | ⚿ を打てれば、メソッドの中で使って比べる |
| 06 = ≡ の意味 | 1.1 | compiler.ft の使い方をさらに読む |
| 4 つ目の括弧と静的な鎖 | 1.3 | figure のクラスを一つ作り、figwindow の変数が見えるか試す |
| Smalltalk-76 が 2 回のクリックをどう見分けるか。Smalltalk-74 と Gypsy のどちらが先か | 2.2 | Smalltalk-76 のソースを読み、イメージで試す |
| 1974〜75 年の Bravo のスクロールと語の選択 | 2.2 | 1976 年 2 月より前の資料を探す |
| 最後の () | 1.3 | 中身を入れてみて振る舞いを見る |
| クラスに括弧の式を送る働き | 1.3 | `c (☞k ← 1)` のあと k を見る |
| class bind | 1.3 | クラス変数を足して使う |
| メソッドの中の説明文の規則 | 1.1 | 取り出したコードで、説明文の位置を調べる |
| 04207 の辞書のクラス | 1.4 | 中身のメソッドを読む |
| arec の flag の意味 | 1.5 | stackclimber と機械語を読む |
| 起動記録の置き場所（スタックか OOZE か） | 1.5 | 機械語の .ACTIVATE と RETN を読む |
| GLOB の意味 | 1.7 | GLOB と TOPLEVEL を比べる |
| filepart のスクロール、parenck | 2.1、2.2 | 実機で操作する |
| Ctrl+B と Ctrl+I の書体 | 2.2 | notes など paragraph のウインドウで試す |
| `S caller noprint`、`S display`、no caller | 2.3 | エラーの窓で打つ |
| `file … old`、`intostring`、ファイル名への filin | 2.4 | 小さなファイルで試す |
| picwindow のメニューと保存 | 3.2 | 実機で操作する |
| figwindow の作り方とメニュー | 3.3 | ソースとコードの初期化コードを読む |
| fontwindow | 3.4 | 注記の行を do it する |
| 音 | 3.6 | organ.check の行を do it する |
| test.st と vmemdebug.ft | 4 節 | 読む |
| クラス本体の 2 語の意味 | 5 節 | 複数のクラスで比べる |
| ロックの表に 105543 が入った時期と理由 | 6 節 | 分からないまま。ooze.sv を保存した時点で入っていた |
| 新しい状態で bitsinto がエラーになる理由 | 0.1 | 調べていない |
