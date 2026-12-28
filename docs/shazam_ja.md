# SHAZAM 操作マニュアル（altorb 用）

(English: [shazam.md](shazam.md))

> このマニュアルは PC の altorb 向けに書いています。altorb の Android 版（アプリ）では操作がいろいろと異なります（マウスはタッチ、キーは画面のボタン）。[Android 版でマニュアルを読むとき](android_ja.md) を見てください。

SHAZAM は、1975 年ごろ Xerox PARC で Smalltalk-72 の上に作られたアニメーションの道具です。絵（セル、cel）を描き、それをコマの並び（ムービー、movie）に並べて動かします。『Personal Dynamic Media』（Kay & Goldberg, 1977）で紹介されていますが、当時の利用者向けの説明書は見つかっていません。このマニュアルは、ソース（shazam.sm、ALLDEFS、ADISP ほか）を読み、エミュレーターで動かして書いたものです。

![描いている途中の画面](img/shazam/screen_draw.png)

対象は、altorb の `ruby setup/setup.rb` が作る **shazam.dsk** です。

---

## 1. 起動する

altorb のフォルダで、次を実行します（`spinel/altospin` でも同じです）。

```
ruby altorb.rb shazam.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" --cmd "RESUME ASMALL.SV"
```

日付、アニメーション用のマイクロコードの読み込み（RAMLOAD。読み込むと Alto が自動で起動し直す）、保存してある世界の再開（RESUME ASMALL.SV）までを、altorb が自動で打ちます。

世界を再開すると init がひとりでに走ります。画面下の文字の窓に「SHAZAM at your service」と出れば準備完了です。

![init のあと](img/shazam/screen_init.png)

- 起動するたびに、保存してある世界から init をやり直すので、いつも同じ状態から始まります。起動したまま最初からやり直すときは `reset` です（9 章）。
- 速さ：altorb は実機の速さで動きます。F11 を押すか `--full-speed` を付けて起動すると、全速（実機の数倍）になります。
- 自分で Executive（OS の上で動くシェル。DOS の COMMAND.COM に当たるもの）から始めるときは、`@a@` と打って Return、起動し直したら `RESUME ASMALL.SV` と打って Return です。`@a@` は、ディスクのコマンドファイル a. を実行する書き方で、a. には `RAMLOAD/N NLRGCODE.MB/F 20/S 0/V; RESUME ASMALL.SV` と書かれています。RAMLOAD が Alto を起動し直すので後半の RESUME までは進みませんが、長い RAMLOAD の行を打たずに済みます。

## 2. 画面と操作の基本

![movie 窓とメニュー](img/shazam/screen_movie.png)

画面には三つの窓があります。

- **movie 窓**（左）：動画を映す窓。
- **cel 窓**（右）：絵を描く窓。movie 窓の copy で開きます。
- **文字の窓**（下）：命令を打ち込み、メッセージが出る所。

窓の中にマウスを入れると、真ん中にその窓のメニュー（3×3 の絵）が出ます。窓から出すと消えます。

### マウス

altorb は、PC のマウスの左・右・中を、Alto のマウスの赤・黄・青に割り当てています。中ボタンのないマウスでは、Alt（Mac は Cmd）を押しながら右クリックすると中ボタンになります。Alto の並び（左・中・右が赤・黄・青）で使うときは、altorb に `--buttons alto` を付けます。このマニュアルのボタンの名前は、既定の割り当てのものです。

| ボタン | 主な使い道 |
|---|---|
| 左（赤） | メニューを選ぶ。描く。select で次の絵へ。move で軌跡を記録する |
| 右（黄） | draw 中に、上の帯から筆・濃淡を選ぶ。select で今の絵を複製する |
| 中（青） | 終わる（draw、select、move の記録） |

### キーボード

- 文字を打てるのは、**マウスが文字の窓にあるとき**だけです。
- 式を実行するのは **↓ キー**（LF）です。Enter ではありません。
- 最後の式の値は自動で表示されます。式の最後にピリオドを付けると、表示されません。
- 計算は右から結び付きます。`mem 6 + mem 68` は `mem (6 + (mem 68))` です。
- 文字の窓の表示は、少し遅れて出ることがあります。

### 右端の三つの無刻印キー

Alto のキーボードの右端には、無刻印キーが縦に三つ並んでいます。上から BLANK-TOP、BLANK-MIDDLE、BLANK-BOTTOM と呼び、altorb では F1、F2、F3 に割り当てています。

BLANK-BOTTOM は Swat キーとも呼ばれ、Alto の OS では次の約束があります（Shift は左の Shift）。

| キー | OS の約束 |
|---|---|
| Shift+BLANK-BOTTOM | 動いているプログラムを打ち切る。プログラムが終わると OS は Executive を動かすので、結果として Executive に戻る |
| Ctrl+Shift+BLANK-BOTTOM | Swat を呼ぶ。Swat は OS に付いているデバッガで、止めた時点のメモリやレジスタを調べたり、続きを実行させたりできる |

ただし SHAZAM（Smalltalk-72）はキーボードを自分で読むので、SHAZAM の中ではこの約束は働きません。altorb で試すと、Shift+BLANK-BOTTOM はただの文字として読まれ、診断の窓が開きました（`done` ↓ で抜けます。9 章）。Executive も OS の上で動くプログラムの一つなので、Executive で Shift+BLANK-BOTTOM を押すと Executive が打ち切られ、始め直されます。なお shazam.dsk の OS では、Ctrl+Shift+BLANK-BOTTOM でも Swat は出ず、同じく始め直しになります。BLANK-TOP と BLANK-MIDDLE は、このマニュアルでは使いません。

### Executive での打ち直し

Executive の > では、BS で消した文字が画面から消えず、`\` に続けて表示されます。たとえば `abc` と打って BS を 2 回押すと `>abc\c\b` と出ます。残っているのは `a` だけです。紙に印字する端末では打った字を消せないので、消した字を書き出して示していました。その頃の慣習を受け継いだ作りなのでしょう。DEL を押すと行全体が取り消され、`XXX` と出て新しい > になります。

### 記号の打ち方

コードは Smalltalk-72 の画面に出るとおりの記号で書いています。altorb では次のキーで打ちます（PC のキーは Alto の同じ位置のキーに写すので、US 配列の刻印で考えてください）。

| 記号 | キー | 意味 |
|---|---|---|
| ← | ←（矢印キー） | 代入 |
| ☞ | Shift+' | 次の語をそのまま渡す。`☞x ← 3` |
| ⇒ | Shift+/ | 条件。`条件 ⇒ (…)` |
| ⇑ | Shift+1 | 値を返す |
| ∢ | Shift+5 | 次の語と照合する |
| ? | Shift+6 | 型などを尋ねる |
| ☺ | Shift+2 | タートル |
| ！ | ↓（LF） | 実行。このマニュアルでは、打つ式の終わりを ↓ と書きます |

文字列の中で ! @ $ % & の字そのものを出したいときは、Ctrl+1、Ctrl+2、Ctrl+4、Ctrl+5、Ctrl+7 を押します。

## 3. はじめての動画

1. マウスを文字の窓に置き、`movie 5` ↓。「Type MOVIE name:」と聞かれます。
2. 名前（例：`ball`）↓。左に movie 窓が出ます。5 コマの、まだ絵のないムービーです。
3. movie 窓のメニューの下段中央 **copy** を左クリック。「SHOW PAINT WINDOW」と出て、右に cel 窓が開きます。
4. cel 窓のメニューの中央 **draw** を左クリック。「DRAW」と出て、窓の上に筆と濃淡の帯が出ます。
5. ボタンを一度離してから、左ボタンを押したまま動かすと描けます。筆や濃淡は、帯の上で**右ボタン**を押して選びます。
6. 描き終わったら**中ボタン**。

   ![描き終えたところ](img/shazam/screen_drawn.png)

7. movie 窓の **singstep** で次のコマへ進み、copy → draw で次のコマの絵を描きます。
8. **play** で続けて再生します。
9. **move** で動きを付けます（6 章）。
10. `movieout 'ball.mov' ball` ↓ でファイルに保存します（7 章）。

作ったばかりのムービーの各コマには、「絵がない」印（freshcel）が入っています。copy すると、そのコマ用の新しい絵が作られます。同じ絵を別のコマで使い回すときは select を使います。

## 4. movie 窓のメニュー

![movie 窓のメニュー](img/shazam/menu_movie.png)

| | 名前 | 働き |
|---|---|---|
| ![](img/shazam/icon_movepic.png) | movepic | 窓を中の絵ごと動かす（MOVE WINDOW） |
| ![](img/shazam/icon_move.png) | move | 動きを付ける（MOVEMENT。6 章） |
| ![](img/shazam/icon_sleep.png) | SLEEP | 窓を眠らせて表示から外す。`ball wakeup` ↓ で戻る |
| ![](img/shazam/icon_singstep.png) | singstep | 再生を止めて 1 コマ進める（STEP TO FRAME n） |
| ![](img/shazam/icon_select.png) | select | 今のコマに入れる絵を選ぶ（下を参照） |
| ![](img/shazam/icon_play.png) | play | 続けて再生する。作った直後のムービーは再生の状態 |
| ![](img/shazam/icon_movewindow.png) | movewindow | 絵はそのままで、窓の枠だけを動かす（MOVE BORDER） |
| ![](img/shazam/icon_copy.png) | copy | 今のコマの絵を cel 窓として開く。絵がなければ新しく作る（SHOW PAINT WINDOW） |
| ![](img/shazam/icon_changewindow.png) | changewindow | 窓の大きさを変える（CHANGE SIZE OF WINDOW） |

**select の使い方**：「SELECT A PICTURE」と出たら、左を押すたびに絵（freshcel、nilpic、cel no 1…）が順に今のコマに入ります。右ボタンを押すと、今選んでいる絵を複製し、新しい cel 窓が今の cel 窓にぴったり重なって開きます。中ボタンで終わります。

- 絵の一覧は `CELS` ↓ で見られます。
- freshcel や nilpic（何も映らない絵）は複製できません。「choose a cel first」と出ます。

## 5. cel 窓のメニューと描き方

![cel 窓のメニュー](img/shazam/menu_cel.png)

| | 名前 | 働き |
|---|---|---|
| ![](img/shazam/icon_movepic.png) | movepic | movie 窓と同じ |
| ![](img/shazam/icon_crossvis.png) | crossvis | 十字線の入／切（cross on. ／ cross off.）。入にすると、draw を始めたとき窓の中心に十字が一瞬出る（コマ間の位置合わせの目印と思われる） |
| ![](img/shazam/icon_sleep.png) | SLEEP | movie 窓と同じ |
| ![](img/shazam/icon_brushselect.png) | brushselect | 筆のメニュー（2×2）を出し、左で 1 つ選ぶ |
| ![](img/shazam/icon_draw.png) | draw | 描く。左で描き、右で帯から選び、中で終わる |
| ![](img/shazam/icon_toneselect.png) | toneselect | 濃淡のメニュー（3×3）を出し、左で 1 つ選ぶ |
| ![](img/shazam/icon_movewindow.png) | movewindow | movie 窓と同じ |
| ![](img/shazam/icon_erasecel.png) | erasecel | この絵を全部消す。**確認は出ません** |
| ![](img/shazam/icon_changewindow.png) | changewindow | movie 窓と同じ |

### draw の帯

![draw の帯](img/shazam/strip.png)

左の 5 つが筆、右の 7 つが濃淡です。帯の上で右ボタンを押して選びます。

| 筆 | | 濃淡 | |
|---|---|---|---|
| ![](img/shazam/icon_brush1.png) | 筆 1（いちばん細い） | ![](img/shazam/icon_tone15.png) | 黒 |
| ![](img/shazam/icon_brush2.png) | 筆 2（起動時） | ![](img/shazam/icon_tone16.png) | 白（下の絵を隠す） |
| ![](img/shazam/icon_brush3.png) | 筆 3 | ![](img/shazam/icon_tone17.png) | 濃いグレー |
| ![](img/shazam/icon_brush4.png) | 筆 4 | ![](img/shazam/icon_T.png) | T：消しゴム（透明に戻す） |
| ![](img/shazam/icon_brush11.png) | 筆 11 | ![](img/shazam/icon_tone19.png) | グレー（起動時） |
| | | ![](img/shazam/icon_tone21.png) | やや明るいグレー |
| | | ![](img/shazam/icon_tone20.png) | 明るいグレー |

絵の各点は、白・黒・透明のどれかです。白は下の絵を隠し、透明は下を透かします。グレーは、黒い点の割合で濃さを表す模様です。

## 6. 動きを付ける（move）

ムービーは、コマごとに「どの絵を」「どこに」出すかを持っています。move は位置を決める命令で、再生中かどうかで働きが変わります。

**再生中（play の後、または作った直後）**

1. move を左クリック。「Currently 1 to 5 are active frames.」のように出ます。
2. **左ボタンを押している間**、マウスの軌跡が記録されます（最大 60 点）。
3. **中ボタン**で記録を終えると、「MOVEMENT has n new frames. How many do you want ?」と聞かれます。
4. マウスを文字の窓に移し、使うコマ数を打って ↓。今のコマの後ろに、そのコマ数分のコマが同じ絵で差し込まれ、記録した位置に並びます。↓ だけなら n コマ全部、0 なら取り消しです。

**一コマ送り中（singstep の後）**

1. move を左クリック。
2. 絵がマウスについてきます。置きたい所で**中ボタン**を押すと、今のコマの位置になります。

**再生の命令**

| 命令 | 働き |
|---|---|
| play（メニュー） | そのムービーを続けて再生する |
| singstep（メニュー） | 止めて 1 コマ進める |
| `playback` | すべてのムービーを 1 コマ目から再生する |
| `singlestep` | すべてのムービーを 1 コマ進める |

**余ったコマ**：`movie 5` で作ったコマは、絵を入れないと freshcel のまま残り、再生すると窓の中心に小さな「::」が出ます。move は今のコマの後ろに差し込むので、元のコマは最後に残ります。select でそのコマに nilpic を入れるか、最初から `movie 1` で作って move で増やすと、この印は出ません。

## 7. 保存と読み込み

作品は、世界の保存（.sv）ではなく、ファイルに書き出して残します。

```
movieout 'ball.mov' ball
reset
moviein 'ball.mov'
```

- **movieout**：ムービー（コマの並びと窓の位置）と、使っている絵を書き出します。
- **reset**：すべてのムービーと絵を捨てて、init の直後の状態に戻します。
- **moviein**：ファイルからムービーを作り直します。途中で「Type MOVIE name:」と聞かれるので、文字の窓で名前を打ちます。絵ごとに「filed picture 13 stored as picture 13」のように出ます（ファイルでの番号と、読み込んだ先の番号）。
- 1 つのムービーで使える絵は 20 枚までです。

**絵 1 枚を読む（picin）**

| 命令 | 働き |
|---|---|
| `picin 'TEMP.'.` | 絵のファイルを新しい絵として読み、新しい cel 窓を開く |
| `picin 'TEMP.' 2` | cel no 2 の絵を、ファイルの絵で置き換える（元に戻せない） |
| `picin 'TEMP.' apic 30` | 絵の番号を直接指定して読む |

select の右ボタンで複製すると、その絵が TEMP. というファイルにも書かれるので、試しに読むのに使えます。

**世界ごと保存する**：init の後の世界は保存できません（保存しても再開できず、「Smalltalk is confused」のようなエラーになる）。setup は init の前に `disp clear. file 'asmall.sv' save ⇒ () init.` で asmall.sv を保存しています。save は保存のときは file を返すので ⇒ () でその行を終え、再開したときは false を返すので init が走ります。

## 8. メモリ

アニメーション版の Smalltalk は、メモリに余裕がありません。足りなくなると、メニューが出ない、ファイルが閉じられない、といったことが起きます。

- 残りは `core` ↓（Smalltalk の領域、語数）、絵の置き場の残りは `space` ↓ で見られます。起動した直後（init のあと）の core は 2500 ほどです。
- setup は、SHAZAM では役に立たないエディター（edit、fix）と show を除いた AALLDEFS で世界を組み立て、そのぶん空きを作っています。SHAZAM の文字の窓は狭く、これらの表示はすぐ流れて使い物にならないためです。filout もこれらを使うので、SHAZAM では使えません。作品は movieout で残してください。

**メモリの並びと、組み立てるときの 2 行**：メモリの上の方には、Smalltalk の領域、絵の置き場、画面のビットマップが順に並んでいます。アニメーション版では画面の上の方を動画用の区画で表示するので、ビットマップの上の部分は画面に出ません。setup が世界を組み立てるときに打つ

```
mem 0161 ← mem 0155 ← mem 074.
expand 0
```

は、絵の置き場の始まりを、その画面に出ない部分まで引き上げ（MMIN と AFREE を XYBITS に合わせる）、空いた 4352 語を Smalltalk の領域に回すものです。絵を作る前（shazam.sm を読む前）に 1 回だけ打ちます。起動の途中などに画面の上の方に出る縞模様は、ここに置かれた絵のデータが見えているものです。

## 9. 困ったとき

| こんなとき | こうする |
|---|---|
| キーを打っても何も出ない | マウスを文字の窓に入れる |
| 式が実行されない | Enter ではなく ↓（LF） |
| メニューが出ない | `core` ↓ で残りを見る。少なければ、作品を movieout で保存してから `reset` ↓（すべてのムービーと絵を捨てる） |
| 画面の更新が止まったまま | エラーの後に起きる。文字の窓で `display run` ↓ |
| 文字の窓に小さな窓（診断の窓）が出た | 止まった式と ⇒ の位置が出ている。`done` ↓ で抜け、`display run` ↓ |
| 最初からやり直したい | `reset` ↓。それでもだめなら altorb を閉じて、もう一度 1 章の手順で起動する |

select、moviein、movieout、move の最後、play、singstep、playback、singlestep は、途中で画面の更新を止めてから戻す作りなので、途中でエラーになると更新が止まったままになります。

**気になる動き**

- メニューの命令のメッセージとプロンプトの点滅が重なると、プロンプトがメッセージの最後の 1 文字を食うことがあります（例：MOVE WINDO）。元のコードの作りです。
- AMISC のマウス座標の比較の 2 か所は符号なしになっていて、マウスを画面の左や上の外へ出すと、カーソルが反対側の端に張り付くことがあります。setup はここを直していません。
- 絵の無い番号に erasecel を使うと止まるかもしれません。メニューの erasecel は今の絵にしか使わないので、普段は起きません。

## 10. メニューにない命令

マウスを文字の窓に置いて打ちます。ball はムービーの名前の例です。

| 命令 | 働き |
|---|---|
| `ball wakeup` | 眠らせた（SLEEP）窓をもう一度出す |
| `ball wakeup noframe` | 枠なしで窓を出す。先に SLEEP で今の窓を眠らせておく。窓にマウスを入れるとメニューと一緒に枠が出て、マウスを出したあとも枠は残るので、枠なしで見せたいときはマウスを入れない |
| `ball reset` | 窓の位置と大きさを初期値に戻して出し直す |
| `ball advance` | 1 コマ進める（再生の状態は変えない） |
| `ball erase` | そのムービーの絵を全部消す（確認なし・元に戻せない） |
| `ball evals (式)` | ムービーの中の変数を使って式を評価する。`ball evals (☞f2 ← 13. update)` で、再生と保存の範囲を 1〜13 コマにする |
| `display stop` ／ `display run` | 画面の更新を止める／再開する |
| `paint brush ← 3` | 筆を番号で選ぶ |
| `paint tone ← (1025 1025)` | 濃淡を 16 ビットの模様の値で指定する（帯の T は `((-1) 0)`） |
| `☞CROSSFLAG ← true` | 十字線を入にする（crossvis と同じ） |
| `☞SWITCH ← true` | `ball` と打ったときなどに出る、ムービーの長い構造の表示を出さないようにする（false で戻る） |

## 11. setup が用意しているもの

shazam.dsk は、Contralto2 が配布している animation.dsk の写しに、setup が次を加えたものです。動かして使えることを優先しており、当時そのままの再現ではありません。

| ファイル | 中身 |
|---|---|
| SMALLTALK | アニメーション版の Smalltalk。setup が当時のソースからビルドしたもの。ADISP のソースは setup/adisp-fix.diff で直してある（窓の境界の比較が符号付きにならず窓が横長になる誤りと、窓の上下の範囲を別の値から戻す誤り）。直す前のソースでビルドすると、配布物の SMALLTALK と 1 バイトも違わない |
| NLRGCODE.MB | アニメーション用のマイクロコード。RAMLOAD で読む |
| ALLDEFS／AALLDEFS | Smalltalk の基本定義と、そこからエディターと show を除いたもの（8 章） |
| shazam.sm | SHAZAM 本体（1975 年 9 月 16 日版） |
| shazamfix.sm | 動かすのに必要な直し。足りない定義の補い、元のコードの誤りの修正、ALLDEFS との食い違いの吸収、picin が止まる問題の修正など。当時の様子を推し量って書いたもの |
| shazamtweak.sm | 使い勝手を良くする拡張。select が 1 回の押下で 1 つ進む、複製できない絵を選んだら知らせる、move で ↓ だけなら全コマを使う、など。setup の `--no-tweak` で外せる |
| shazammenus | メニューの絵。元のファイルが残っていないので、1975 年の動画をもとに描き直したもの（12 章） |
| asmall.sv | 上を読み込み、init の前で保存した世界。再開するたびに init が走る（7 章） |

## 12. メニューの絵を直す

メニューの絵は altorb の setup/shazammenus.txt に、点の並びで書いてあります（# が黒、空白が白、. が透明）。12×12 がメニューの絵、10×10 が draw の帯の絵です。メニューは押した位置で命令が決まるので、絵を変えても働きは変わりません。

1. shazammenus.txt を直す。
2. shazam.dsk を消すか名前を変えてから、`ruby setup/setup.rb shazam` を実行し直す。

絵のファイルだけを作って入れ替えることもできます（altorb を閉じてから）。

```
ruby setup/shazammenus.rb setup/shazammenus.txt shazammenus
ruby altofs.rb shazam.dsk put shazammenus shazammenus
```

絵は起動のたびに init で読まれるので、入れ替えたら 1 章のとおり起動し直すだけです。

## 13. 確かめた範囲

このマニュアルの操作は、ContrAlto の上で次の表のとおり確かめました。altorb では、1 章の起動（init を含む）、3 章の 1〜6（movie を作り、copy・draw で描いて中ボタンで終える）と、SLEEP のあとの `ball wakeup noframe` を確かめています。そのほかの操作も、同じソフトウェアが動くので同じように動くはずですが、altorb ではまだ一通り試していません。

| 操作 | 結果 |
|---|---|
| movie 5 → 名前 | movie 窓が出る |
| copy → draw → 描く → 中で終わり | cel 窓に描ける |
| draw 中に帯で右ボタン | 筆・濃淡が変わる |
| 濃淡の白・T | 白で塗る・消して透明に戻す |
| SLEEP → ball wakeup | 窓が消え、また出る |
| movewindow・changewindow・movepic | 枠が動く・大きさが変わる・絵ごと動く |
| play | コマが切り替わり続ける |
| play 中に move → 軌跡 → 中 → 数 | コマが増えて軌跡どおりに動く |
| singstep、その後に move → 右 | 1 コマ進む・そのコマの位置が変わる |
| select で左を順に／右ボタン | 絵が 1 つずつ入る／複製される |
| brushselect・toneselect・erasecel | 選べる・絵が全部消える |
| movieout → reset → moviein | 元どおりに戻る |
| picin 'name'. | 絵のファイルが新しい絵になる |
| playback・singlestep、ムービー 2 つ | すべてのムービーに効く・独立に動く |
| ball evals (☞f2 ← 13. update) | 再生が 1〜13 コマになる |

ボタンの細かな挙動（select の進み方、move の ↓ だけの扱いなど）や、10 章の命令の一部（advance、erase など）は、ソースを読んで書いたもので、動かしての確認はしていません。
