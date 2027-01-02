# Smalltalk-74 の手引き

Smalltalk-74 は、Xerox PARC で Smalltalk-72 の次に使われた Smalltalk です。ほどなく Smalltalk-76 に置き換えられました。Dan Ingalls によれば、救い出された 120 枚のディスクパックのうち、Smalltalk-74 が入っていたのは 1 枚だけでした。2026 年 12 月、Diego Gomez Deck さんたちが、Humberto Naves さんの alto_files にあるディスク st76boot.dsk の ooze.sv が Smalltalk-74 であることに気付き、エミュレーター Interim で動かして公開しました。Diego さんたちは、Ingalls が論文に書いているのと同じウインドウと同じ不具合があることから、その 1 枚と同じディスクだと考えています。

ooze.sv を再開すると、1977 年 10 月 6 日に誰かが保存したままの画面が戻ります。command.central、買い物のメモ（notes）、時計（clock）のウインドウ、Alan Kay の小切手、Scientific American の記事の書き出しです。

Smalltalk-74 にはマニュアルが残っていません。この手引きは、ooze.sv のメモリの中にあるクラスとメソッドのコード、ディスクに残るソース、Smalltalk-72 のマニュアル、それに altorb で動かして確かめた結果から書いています。確かめていないことは、そう書いてあります。

手引きは四つの部に分かれています。

- 第 1 部 言語：Smalltalk-72 と比べて何が同じで、何が変わったか
- 第 2 部 処理系：編集、do it、ウインドウ、エラーとデバッガー、ファイル
- 第 3 部 組み込みのアプリケーション：記事と小切手、絵、図形、フォント、時計
- 第 4 部 Smalltalk-76 への準備：Smalltalk-74 の中で Smalltalk-76 のメソッドをコンパイルしてみる

Smalltalk-74 の成り立ちは、Dan Ingalls の論文 "The Evolution of Smalltalk: From Smalltalk-72 through Squeak"（HOPL IV、2020 年）の 4 章に詳しく書かれています。Ingalls によれば、Smalltalk-72 から変わった主な点は、起動記録とクラスが本物のオブジェクトになったこと、クラスのメソッドを一つずつ数秒で定義し直せるようになったこと、OOZE（Ted Kaehler と Dan Ingalls）がオブジェクトをディスクに置いて必要な分だけ主記憶に呼び込むようになったこと（Alto の約 30K バイトで 1M バイトを超えるデータを扱えました）、BitBlt（Dan Ingalls）、マウスで範囲を選んで見たとおりに編集できるテキストのウインドウです。Alan Kay は HOPL の論文（1993 年）で、Smalltalk-74 で加わったものとして、本物の messenger オブジェクトと、クラスごとのメッセージの辞書を挙げています。Ingalls は Smalltalk-74 を「いちばん遅い Smalltalk」と呼んでいます。後継の Smalltalk-76 は Smalltalk-74 の上で組み立てられ、それが Smalltalk-74 の役目を終わらせました。

## 用意と起動

`ruby setup/setup.rb st74` で、次の二つができます（st76boot.dsk がなければ先に取ってきます）。

| ファイル | 中身 |
|---|---|
| st74.dsk | st76boot.dsk の写し。手を加えていません |
| st74fix.state（と st74fix.state.dsk） | ooze.sv を再開して menu を直した直後の Alto。OOZE の不具合も一つ直してあります（付録 B） |

Smalltalk-74 は Alto II XM でしか動きません（素の Alto II では Swat に落ちます）。st74fix.state には XM であることも入っています。

ふつうは直した状態から始めます。

```
ruby altorb.rb --state st74fix.state --clock-year 1977
```

`--clock-year 1977` は、左下の時計に日付を出すためのものです（3.5 節）。終えるとき、ディスクの変更は st74fix.dsk に書き出されます。st74fix.state から始め直せば、いつでも 1977 年の画面に戻れます。

保存されたままの姿（menu が壊れている状態）から始めるときは、次のようにします（付録 A）。

```
ruby altorb.rb st74.dsk --xm --cmd "resume ooze.sv"
```

Smalltalk-74 は遅いので、spinel/altospin で動かすと快適です。CRuby では、ボタンを押してから応えるまでに数秒かかることがあります。どちらでも、オブジェクトをディスクから呼び込む間は応えが遅れるので、ボタンは少し長めに押してください。

マウスの左ボタンが RED、右ボタンが YELLOW、中ボタンが BLUE です（altorb の既定）。

---

# 第 1 部 言語

Smalltalk-74 の書き方は、ほとんど Smalltalk-72 のままです。大きく変わったのは、クラスの作り方（メッセージの辞書）と、起動記録が本物のオブジェクトになったことです。この部では、Smalltalk-72 のマニュアルを知っている人に向けて、同じ点と違う点を並べます。

## 1.1 記号とキー

記号の字は Smalltalk-72 と同じです。打ち方は次のとおりです。

| 記号 | 意味 | キー |
|---|---|---|
| ← | 代入 | ← キー（PC の左カーソルキーが Alto の矢印キーになります。Shift+- では別の字になります） |
| ☞ | 評価しないで、そのまま | `"`（Shift+'） |
| ⇒ | 条件 | `?`（Shift+/） |
| ⇑ | 値を返す | `!`（Shift+1） |
| ∢ | メッセージをのぞいて、一致すれば読み進める | `%`（Shift+5） |
| ⒮ | 次の語を受け手の文脈で評価する | Ctrl+S（画面では 's に見えます） |
| タートル（笑顔の記号） | 画面に絵を描くペン | `@`（Shift+2） |

⦂（語をそのまま受け取る）もコードの中でよく使われていますが、打ち方は確かめていません。

Smalltalk-74 のコードには、Smalltalk-72 には無かった記号もいくつか出てきます。⌾（二つの数から点を作る。`1000 ⌾ 1000`）、点から長方形を作る演算（字形は未確認）、≥、≡（compiler が使う。同じオブジェクトかどうか）です。

Alt+V（Mac は Cmd+V、または Shift+Insert）で、クリップボードの文を打ち込めます。← や ☞ のような記号もそのまま貼り付けられ、改行は Return として打たれます。

## 1.2 変わらないところ

- **受け手がメッセージを読む**：受け手が、後に続くメッセージの流れを自分で読みます。メソッドの中では、: で値を、∢ でのぞいて一致すれば読み進めます。たとえば `point understands ☞tst ☞(∢on ⇒ (⇑1) ⇑2)` のあと、`p tst on` は 1、`p tst` は 2 になります。
- **受け取られないメッセージは素通りする**：受け手が読まなかった語は、次の式として評価されます。`☞zork ← 9. p zork` の値は 9 です。Smalltalk-72 の `(AREC 7)` が 7 になるのと同じです。zork に値がなければ No Val のエラーになります。メッセージの辞書になっても、「分からないメッセージ」というエラーはありません。
- **⇑ で返した値が、呼び手の残りのメッセージを読む**：`point understands ☞three ☞(⇑3)` のあと、`p three + 4` は 7 になります。
- **右から計算する**：`3+4*2` は 11 です。
- **比較は受け手か false を返す**：`3<4` は 3、`3>4` は false です。
- **条件と繰り返し**：`a ⇒ (b) c`、`for i ← 1 to 10 do (…)`、`done`、`again` は Smalltalk-72 と同じです。ただし繰り返しは `repeat do (…)` と書きます。Smalltalk-72 の `repeat (…)` は繰り返しません。do が無いので (…) は受け取られず、次の式として 1 回だけ評価されます。
- **数**：先頭が 0 の数は 8 進です（`0177777`）。浮動小数点数もあります。
- **ベクトル**：`☞(a b c)` は書いたとおりのベクトル、`{a b c}` は要素を評価して作るベクトルです。

## 1.3 クラスの定義

Smalltalk-72 では、`to 名前 一時変数 : インスタンス変数 : クラス変数 (本体)` でクラスを作り、本体の一つの式が ∢ でメッセージの語を一つずつ調べて振り分けていました。Smalltalk-74 では、セレクター（メッセージの最初の語）ごとにメソッドを持ちます。

クラスは class で作ります。

```
☞名前 ← class ((一時変数)(インスタンス変数)(クラス変数)(借りる名前)) (初期化) (セレクター (本体) セレクター (本体) …) ().
```

- 一つ目の括弧の中の四つ：一時変数、インスタンス変数、クラス変数、それに、自分の変数ではなく別のクラスの変数を使う名前（1.4 節）。
- 二つ目の括弧：初期化のコード。クラスの名前を評価するとインスタンスができ、このコードが走ります。コードは : で、クラス名の後に続く値を受け取れます。
- 三つ目の括弧：セレクターと本体を並べて、メソッドをまとめて書けます。
- 最後の () の意味は分かっていません。

試してみます。

```
☞c ← class ((a)(n)(k)()) (☞n ← :) (get (⇑n) twice (⇑n*2)) ().
☞x ← c 5.
x get
```

`x get` は 5、`x twice` は 10 になります。

ディスクのソースでは、クラスを空の括弧で作ってから、初期化とメソッドを一つずつ足す書き方が多く使われています。

```
☞menu ← class ((pt i bits)(str text thisline frame but)(pt2)()) () () ().
menu initcode ← ☞(…).
menu understands ☞bug ☞(…).
```

- `クラス initcode ← ☞(コード)`：初期化のコードを決めます（ソースでは `menuinitcode` と一語に書いてありますが、打ち込むときは `menu initcode` と分けると通ります）。
- `クラス understands ☞セレクター ☞(本体)`：メソッドを足します。ファイルを開いたウインドウの中で一つのメソッドを直して do it すれば、そのメソッドだけを定義し直せます（Ingalls の言う、数秒での定義し直し）。
- `クラス evals (式)`：クラスの文脈で式を評価します。クラス変数に値を入れるのに使います（`c evals (☞k ← 42)` で、クラス変数 k が 42 になります）。
- 変数の番号は、一時変数が 0 から、インスタンス変数が 32 から、クラス変数が 64 から振られます。

## 1.4 メッセージの辞書

どのクラスにも、セレクターからメソッドを引く表（メッセージの辞書）があります。メッセージが届くと、最初の語をこの表で引き、見つかったメソッドを実行します。見つからなければ、その語は受け取られずに素通りします（1.2 節）。

どのクラスにも自動で入るメソッドが二つあります。

- `is`：`p is ?` は自分のクラスの名前（point）を返し、`p is point` は true です。
- `Sfordbug`：デバッガーのためのもの。

⒮（次の語を受け手の文脈で評価する）は、自動では入りません。class、arec、table と、rectangle、textwindow、paragraph など、⒮ を定義したクラスだけが持っています。rectangle では `r⒮origin` で変数が読め、`r⒮origin ← point 5 6` で代入もできます。point は ⒮ を持たないので、`p⒮x` は ⒮ が素通りして No Val になります。

**借りる名前と静的な鎖**：クラスの定義の一つ目の括弧の四つ目に書いた名前は、自分の変数ではなく、静的な鎖（statichain）の先のクラスの変数を指します。図形のクラス（figline や figbox など）はここに `allobjects origin` と書き、定義のあとに `figline (☞statichain ← figwindow itself.)` として、鎖の先を figwindow にしています。こうして、図形のどのクラスからも、figwindow が持つ図形の一覧（allobjects）と原点（origin）を使えます。この読み方はソースから読み取ったもので、動かして確かめてはいません。

## 1.5 起動記録（arec）

メソッドを実行している間の状態は、起動記録（arec のインスタンス）に入っています。Smalltalk-74 では起動記録が本物のオブジェクトで、メソッドの中から `AREC` で今の起動記録を取り出せます。`(AREC is arec) print` は true、`(arec is class) print` も true です。

起動記録のインスタンス変数は次のとおりです。

| 変数 | 中身 |
|---|---|
| arinst | 受け手（そのメソッドの SELF） |
| caller | 呼び手の起動記録 |
| global | 大域の文脈 |
| message | 読み取り中のメッセージ |
| code、pc | 実行中のコードと、その中の位置 |
| ardictionary、temp0〜temp3、tempext、extra、resume、max、flag | 辞書、一時変数の入れ物など |

arec は ⒮ を持っているので、`AREC⒮arinst` のように変数を読み書きできます。メソッドの中の `AREC⒮arinst` は受け手そのもので、`AREC⒮caller` は呼び手の起動記録です。

```
point understands ☞who ☞(⇑AREC⒮arinst).
point understands ☞cal ☞(⇑AREC⒮caller).
```

`eq p who p` は true、`(p cal) is ?` は arec になります。ここで `⇑AREC` と書いても、起動記録をそのまま返すことにはならない点に気をつけてください。⇑ で返した値は、呼び手の残りのメッセージを読むからです（1.2 節）。

起動記録が答えるメッセージは、Nextval・Nextok・Nextpeek・Peek・evaluate・Return（どれも機械語のプリミティブ）と、⒮・is・Sfordbug です。名前から見て、Nextval は値を受け取る :、Nextok は語をそのまま受け取る ⦂、Return は返す ⇑ に当たり、Nextpeek と Peek はメッセージをのぞく ⚿ や ∢ に当たるものと考えられます（どれがどれかは確かめていません）。Smalltalk-72 ではインタープリターがじかに扱っていたメッセージの受け取りを、Smalltalk-74 では起動記録が受け持っているように見えます。Alan Kay が「messenger が本物のオブジェクトになった」と書いているのは、このことと考えられます。

起動記録を使う例が、システムの中に二つあります。

- **プロセスの切り替え（Scheduler）**：`CurrentProcess suspend AREC⒮caller` で呼び手の起動記録を今のプロセスにしまい、`AREC⒮caller ← CurrentProcess resume` で別のプロセスの起動記録に付け替えます。メソッドから戻る先を書き換えることで、別のプロセスに移ります。
- **デバッガー（stackclimber）**：エラーのとき、`arec ← arec⒮caller` で呼び出しの列をたどり、`arec⒮code` と `arec⒮pc` でその場所のコードを表示し、その起動記録の文脈で式を評価します（2.5 節）。

## 1.6 関数

クラスとは別に、名前の付いた関数を作れます。

```
☞g ← function (x) (☞x ← :. ⇑x*x).
g 5
```

`g 5` は 25 です。一つ目の括弧が一時変数、二つ目が本体で、本体は : で引数を受け取ります。関数は、コード、辞書、一時変数の数、静的な鎖（fstatichain）、変数を持つオブジェクトです。ディスクのソースでは、ファイルの読み込みの下請け（`makerun`、`scannum` など）や逆コンパイラー（`decompile`）が関数で書かれています。

## 1.7 組み込みのクラスのメッセージ

よく使う組み込みのクラスが答えるメッセージです（一部）。

| クラス | メッセージ |
|---|---|
| number | + - * / \ < > = ≤ ≥ ≠ mod min max ⌾（点を作る） print base8 extract ipow |
| atom | eval ← chars print iskeyword |
| vector | [ ]（添え字）length + map find print |
| string | [ ] length + = atomize asVector hash asBytes word print |
| table | enter lookup has names delete print |
| class | understands is evals print bind ⒮ |

`stringof x` は x を印字した文字列を返します。`x base8` は 8 進の文字列です。

---

# 第 2 部 処理系

## 2.1 ウインドウ

画面のウインドウは、スケジューラー（sched）に並んだオブジェクトです。マウスが入ったウインドウに順番が回り、そのウインドウがマウスとキーボードを扱います。ウインドウは、マウスが入ったとき（firsttime）、中にいる間（eachtime）、出るとき（lasttime）のメッセージを受け取ります。

command.central などのテキストのウインドウ（textwindow）では、ボタンの役割は次のとおりです。

- **RED**：文字を選ぶ（2.2 節）。
- **YELLOW を押したまま**：編集の menu（2.3 節）。
- **左端の灰色の縦の帯**：スクロール。白い棒が、全体の中で見えている位置と長さを示します。RED で先へ、BLUE で後ろへ進み（進む行数はマウスの高さで決まります）、YELLOW で帯の中の位置に比例した所へ跳びます。コードから書いたもので、確かめてはいません。

> **歴史のメモ：スクロール**　三つのボタンの割り当ては Bravo と同じです。Bravo のマニュアル（1976 年 2 月）では、スクロールバーで RED を押すとカーソルの行が上端に来て、下のボタンで上端の行がカーソルの位置まで下がり、YELLOW で文書全体の中の位置へ跳びます（本の小口に親指を差し込んで開く、とたとえています）。Smalltalk-76 のスクロールバーは RED だけを使い、バーの右半分で押すと進み、左半分で押すと戻り、位置を示す四角も RED でつかんで動かします。Engelbart の NLS（1970〜77 年の資料）にはスクロールバーがなく、文書を一続きの巻物に見立て、Jump というコマンドでマウスで指した文を画面の上端に移して読み進めます。Gypsy は、ソースにマウスでのスクロールを外した跡があり、キーセット（5 つのキー）でスクロールします。
- **BLUE を押したまま**：ウインドウの menu。move（枠を引き直す）、close（閉じる）、read（そのウインドウのファイルを読み込んで評価する）、backup（ファイルに保存する）、restore（保存した内容に戻す）。

menu は、前回実行した項目が選ばれた状態で開きます。そのままボタンを放せば、同じコマンドをもう一度実行できます。別の項目を実行するときは、その項目までマウスを動かしてからボタンを放します。

画面全体を描き直すコマンドはありません。元の画面に戻すには、command.central にもともとある次の行を do it して記事と小切手を描き、command.central、notes、時計はそれぞれの中を RED でクリックして描き直させます。

```
@ erase. showsa showcheck
```

command.central には `sched map ☞(each is window ⇒ (each reveal))` という行もありますが、これはウインドウを全部出し直す式ではありません。sched にはテキストのウインドウ（textwindow）、時計、絵のウインドウ（picwindow）なども並んでいますが、reveal を受け取るのは window のインスタンス（記事の段や小切手の文字を入れた窓）だけなので、この行はそれらだけを描きます。showcheck も同じ式で小切手の文字を描いています。

## 2.2 テキストの編集

- **RED でクリック**：そこに挿入点が来ます。**ドラッグ**で範囲を選びます。挿入点の上をもう一度クリックすると、その語を選びます。
- **キーを打つ**：選んだ範囲が、打った文字に置き換わります。マウスはそのウインドウの中に置いておきます。
- **BS**：1 字消します。**DEL**：いま打った分を消します。**ESC**：打ち終えて、いま打った文字を選びます。
- **字の見た目**：書式付きの段落では、選んだ範囲を Ctrl＋キーで太字や斜体、別のフォントにできます（ソースの注記では Ctrl+B が太字、Ctrl+I が斜体、Ctrl+0〜9 がフォント）。確かめてはいません。

> **歴史のメモ：語の選択**　今のダブルクリックによる語の選択の、始祖的な挙動の一つです。ただし、2 回のクリックを時間の間隔で見分けるのではありません。1 回目のクリックで挿入点がそこに移っているので、「挿入点の上をもう一度クリックした」ことで見分けます（peditor の selecting）。Smalltalk-72 のマニュアルの例の編集プログラムには、語を選ぶ操作はありません。同じころ PARC では、Larry Tesler と Tim Mott の Gypsy（1975 年初めに完成）が、Mott の発案で「ダブルクリックで語を選ぶ」操作を入れていました。Gypsy のソース（1975 年）は、ボタンを放したあと 250 ミリ秒待ち、その間に同じボタンがまた押されれば語を選ぶ、という時間で見分ける作りです。Bravo（1976 年のマニュアル）は、YELLOW の 1 回のクリックで語を選びます。

> **歴史のメモ：挿入点は長さ 0 の選択**　挿入点は、両端が同じ位置にある長さ 0 の選択です（peditor では loc1 と loc2 が等しい）。打った文字はいつも選んだ範囲を置き換えるので、挿入、追加、置き換えのモードを切り替える必要がありません。この作りは、Smalltalk-72 のマニュアルの例「A Sample Text Editor」にすでにあり、挿入の操作一つで挿入、追加、置き換え、削除ができると説明しています。Smalltalk-74 の peditor は、変数の名前（loc1、loc2、p1、p2、buf、pdisp）までこの例と同じです。Alan Kay は、何人かが同時にこの解決にたどり着いたと書き、自分の道筋をこう回想しています。初心者の大人たちが Smalltalk で段落エディターを作るのに苦労していたので、週末に見本の段落エディターを書き、挿入、置き換え、削除の区別をなくした。選択が字と字の間にも置けるので、幅 0 の選択が挿入、選択を幅 0 の文字列で置き換えるのが削除になる、という作りです。得意になって見せたところ、Tesler は同じ考えをすでに新しい Gypsy で動かしていて、逆にそれを見せられました（Tesler は Peter Deutsch の示唆をもとに作った、と Kay は書いています）。Kay は、考えが「in the air」のときは発明などそんなものだ、と結んでいます。Tesler は 1981 年の記事で、挿入、追加、置き換えのモードが置き換えの一つのモードにまとまり、一つのモードはモードがないのと同じだ、と説明しています。

## 2.3 do it と、結果の見方

YELLOW の menu は、undo、copy、paste、cut、do it、(...)、open、include です。

- **undo**：直前の置き換えを元に戻します。
- **copy**：選んだ範囲を Scrap（貼り付けの中身）に入れます。**cut**：消して Scrap に入れます。**paste**：選んだ範囲を Scrap で置き換えます。
- **do it**：選んだ範囲を Smalltalk の式として、一つずつ読んで評価します。式は TOPLEVEL という大域の起動記録の中で評価されます。
- **open**：選んだ名前のファイルを、ウインドウに開きます。**include**：選んだ名前のファイルの中身を、そこに差し込みます。

do it の結果は、文字にして Scrap に入ります。そのため、式を選んで do it し、続けて paste を選ぶと、選んだ式がその結果に置き換わります（`3+4` を選んで do it、paste で 7）。式を残したいときは、do it のあとで式の後ろをクリックしてから paste します。

試すときは、command.central の中で式を打ち、ESC で選び、do it します。st74fix.state で最初に menu を開いたときは undo が選ばれているので、do it はその四つ下です。一度 do it したあとは、開いたその場で放せば do it になります。

- **足し算**：`disp clear. cr. (3+4) print.` 画面の上の方に 7 が出ます。
- **タートル**：`@ wide 1. for i to 100 do (@ go i*3 turn 89)` ウインドウの上に渦巻きを描きます。

## 2.4 画面の上の表示（disp）

`print` は、画面の上にある表示の場所（disp）に書きます。`disp clear` で消し、`cr` で改行します。エラーの知らせも、ここに出ます。

## 2.5 エラーとデバッガー

エラーになると、画面の上に ERROR と理由（No Val や Non-numeric or undefined operand. など）が出て、その下に止まった場所の前後のコードが出ます。止まった位置は ⇒ で示され、その前の 6 語と後の 5 語が見えます。

```
No Val
. . . ← point 3 4 . p ⇒ zork
```

そのまま、ここで式を打って **LF** キーで評価できます（PC では ↓ キー。画面では太字の ! に見えます）。`3+4` と打って LF で 7 が出ます。止まった場所を調べるには、S を使います。S は、止まった場所の呼び出しの列をたどる道具（stackclimber）です。

| 打つもの | すること |
|---|---|
| `S caller` | 一つ呼び手にさかのぼって、その場所のコードを表示する |
| `S caller noprint` | 表示せずに、一つさかのぼる |
| `S evals 式` | その場所の起動記録の文脈で、式を評価する |
| `S display` | 今の場所を表示し直す |
| `S is?` | stackclimber |

たとえば、`point understands ☞bad ☞(☞q ← 5. ⇑q + zork)` を定義して `p bad` を do it すると、No Val で止まります。そこで、次のようになります。

- `S evals q` は 5 です。止まったメソッドの一時変数が見えます。
- `S caller` は `. . . ← 5 . ⇑ q + ⇒ zork` です。メソッドのコードと、止まった位置が出ます。

入力を直すキーは、BS（1 字）、Ctrl+W（1 語）、Ctrl+X（1 行）です。Ctrl+B で前の入力を出し直せます。**Ctrl+D** で抜けると、エラーの表示が消え、ウインドウが描き直されて元の操作に戻ります。

エラーの中でまたエラーを起こすと、一段深いエラーになります。そこで `S caller` を打つと `. . . cr read ⇒ eval print` が見えます。これは、エラーのあとで打った式を読んで評価して表示する、対話の部分そのものです。

## 2.6 ファイル

ファイルは file のオブジェクトで読み書きします。

```
☞f ← file 'memo.'. f ← 'hello'. f ← 13. f close
```

- `file '名前.'` で書き出し用に開きます。`file '名前.' old` で、あるファイルを開けるように作られています（確かめていません）。
- `f ← 文字列` で書き足します。`f ← 数` は、その文字コードの字を 1 字書きます（13 は改行）。
- `f close` で閉じます。閉じないと中身がディスクに残りません。
- `f intostring` で、中身を文字列として読めるように作られています（確かめていません）。

ファイル名は Alto の名前で、最後に `.` を付けます。テキストのウインドウの BLUE の menu の read は、そのウインドウのファイルを読み込んで、中の式を評価します（filin）。

---

# 第 3 部 組み込みのアプリケーション

## 3.1 記事と小切手

command.central にもともとある行 `@ erase. showsa showcheck` を選んで do it すると、画面を消して、Scientific American の記事と Alan Kay の小切手を描き直します。記事は書式付きの段落（paragraph）と書体（altostyle）で、小切手は図形と書体で描かれています。

## 3.2 絵（picwindow）

点で描く絵のウインドウです。

```
sched ← picwindow 'sketch.pic'
```

を do it してから、YELLOW をクリックした所に、幅 400、高さ 250 のウインドウができます。名前のファイルがあれば読み込み、無ければ新しく作ります。

- **RED**：今の道具で描きます（初めは draw）。
- **YELLOW の menu**：brush（ブラシの形を RED のドラッグで決める）、paint（ブラシで塗る）、block（長方形を塗る）、draw（手描き）、line（直線）、blowup（拡大して点を打つ）、tone（black dkgray gray ltgray white）、mode（store OR XOR AND）、pen（fine medium coarse wide）、grid（1 2 4 8 16 32）。
- **BLUE の menu**：move grow close backup restore。ウインドウから出るとき、変更があれば保存します。

ウインドウができるところまでは確かめました。menu の中身はソース（userpics.ft）とコードから書いています。

## 3.3 図形（figwindow）

線（figline）、箱（figbox）、文字（figtext）、円（figcircle）、弧（figarc）、手描き（figdraw）などの図形がそれぞれオブジェクトで、has（その点を含むか）、show、erase、cut、paste、print のメッセージに答えます。図形は allobjects に集められ、figwindow の中で描かれます。YELLOW で図形の種類を選んで RED で描き、BLUE の menu から保存（名前.fig.）と読み込みができるように作られています。figwindow の作り方と menu の全部は確かめていません。

## 3.4 フォントエディター（fontwindow）

フォントの字を点で編集するウインドウです。ソース（userfont.ft）の注記に、次の使い方が書いてあります。

```
showcursor bug2cursor repeat do (button 1 ⇒ (done)) sched ← ☞Currentfont ← fontwindow textframe⒮(STstyle) 1 at mp
```

を do it して YELLOW を押すと、その場所に、フォント 1 を編集するウインドウができます。

- RED で点を黒く、YELLOW で白くします。BLUE で字の幅を決めます。
- キーを打つと、その字に切り替わります。DEL で閉じます。
- `Currentfont setascent 2`、`Currentfont setdescent 2`、`Currentfont setchar 046`、`Currentfont setwidth manual 5` で、高さや字の幅を変えます。

動かしてはいません。

## 3.5 時計（clock）

左下の clock ウインドウは、OS の時計を読んで、曜日・日付・時刻を出します。ウインドウの中をクリックすると描き直されます。

OS は本来、起動時にネットワークの時刻サーバーから時刻を取りますが、altorb にはネットワークが無いので、そのままでは 1901 年 1 月 1 日から進むだけです。一方、時計のプログラム（userclock.ft）は年を 1977 で決め打ちしていて、1977 年の範囲を外れると日付の代わりに「Date not set」と出します。そこで `--clock-year 1977` を付けて起動すると、OS の時計を、今日の月日と今の時刻を 1977 年にしたものに合わせます。曜日は 1977 年のその日の曜日です（1977 年に無い 2 月 29 日は 28 日にします）。

Executive で `SetTime` を使っても時計は合わせられます（日付と時刻の間は `01/01/77,1234` のように `,` でつなぎます。空白を打つとそこで入力が終わります）。ただ、st74fix.state は Executive を通らずに始まるので、このオプションを使います。setup 直後の画面に出ている October 6, 1977 は、1977 年に保存されたときの表示が残っているものです。

## 3.6 メモ（notes）

右上の買い物のメモは、テキストのウインドウです。第 2 部の編集がそのまま使えます。

---

# 第 4 部 Smalltalk-76 への準備

Ingalls の論文によれば、Smalltalk-76 は、動いている Smalltalk-74 の中で丸ごと組み立てられ、コンパイラーも Smalltalk-74 で書かれました。このディスクと ooze.sv には、その途中の姿が残っています。新しい系のクラスを定義し、メソッドをバイトコードにコンパイルし、それを逆コンパイルして読み返すところまでを、Smalltalk-74 の中で試せます。

## 4.1 ディスクにあるもの

command.central の `userface.cm compiler.cm` の行の compiler.cm は、次のファイルをウインドウに開く手順です。

- **bootstrap.st と bootstrap2.st**：「The New Improved SMALLTALK System Definition」、1977 年 6 月 12 日、<INGALLS>bootstrap.st。`Class new title: 'Object'; subclassof: nil` のように、Smalltalk-76 の書き方で新しい系のクラス（Object、Class、Context、Number、Integer、Float、String、Vector、Point など）を定義しています。bootstrap2.st には、読み取り（Reader）とコンパイラー（Compiler）があります。
- **genclass.ft**：Smalltalk-74 の中で、新しい系のクラス、メッセージの辞書、記号の表、起動記録を表すクラス（genClass、genMessageDict、genSymbolTable、genContext など）。bootstrap.st を Smalltalk-74 で評価すると、これらのオブジェクトができます。
- **compiler.ft**：Smalltalk-74 で書かれた、Smalltalk-76 の書き方（[ ] のブロック、キーワードのメッセージ、; で続けて送る書き方）をバイトコードにするコンパイラー。
- **comext.ft**：Ted Kaehler の拡張。「ugly print of bytecodes」と題した逆コンパイラー（decompile）があります。
- **compiler.output**：コンパイルしたメソッドの逆コンパイルの結果がたまっていくファイル。
- **launch.ft、vmemwriter.ft、zone.ft、oopspy.ft、newPM.ft**：新しい系のオブジェクトを、新しい系の仮想記憶の形でディスクに書き出すための道具。
- **simulate.ft**：bootstrap.st は「完全な模擬器が simulate.ft にある」と書いていますが、このディスクの simulate.ft は中身が空（0 バイト）です。

ooze.sv は、bootstrap.st を読み込んだ状態で保存されています。Object、Class、Number は genClass のインスタンス、Smalltalk と Undeclared は genSymbolTable のインスタンスで、compiler も入っています。

## 4.2 メソッドをコンパイルしてみる

command.central で次の行を打って do it します。

```
Object understands: 'double: n [!n+n]'
```

genClass の `understands:` が、文字列を compiler でコンパイルしてメッセージの辞書に入れ、逆コンパイルした結果を compiler.output の最後に足します。compiler.output をウインドウに開く（名前を選んで open）と、次の行が増えています。

```
Object.double:
1 args; 1 temps, 2 stack, 0 literals; 5 words total.
n n + !
```

クラスも作れます。

```
Class new title: 'Counter'; subclassof: Object; fields: 'count'.
Counter understands: 'bump [count←count+1. !count]'.
Counter understands: 'count [!count]'
```

compiler.output には次の行が足されます。

```
Counter.bump
0 args; 0 temps, 2 stack, 0 literals; 7 words total.
1 count + stopop count count !
Counter.count
0 args; 0 temps, 1 stack, 0 literals; primitive: 40; 3 words total.
```

インスタンス変数を返すだけのメソッド（count）は、コードを作らずに「primitive: 40」になります。変数を速く読み出すための、コンパイラーの工夫です。

バイト列そのものを見ることもできます。

```
☞c ← compiler new. c compile 'double: n [!n+n]' in Object. c code
```

`c code` の中身は `0 0 3 1 1 6 16 16 176 131` です。初めの 6 バイトが見出し（primitive の番号、一時変数とスタックの大きさ、引数の数、一時変数の数、リテラルの数から決まる長さ）で、続く `16 16 176 131` が本体です。16 は一時変数 n を積む、176 は +、131 は値を返す、という意味です。

`max: x [self<x?[!x] !self]` をコンパイルすると、本体は `16 113 178 153 16 131 113 131`、逆コンパイルは `x self < bfp2 x ! self !` です。引数を先に積み、受け手（self、113）を後に積んでから、演算子（178 は <）を実行します。153 は、偽なら 2 バイト先へ飛ぶ命令です。

## 4.3 バイトコードの表

compiler.ft の表から、バイトコードの割り当てを抜き出します。

| 番号 | 意味 |
|---|---|
| 0〜15 | インスタンス変数を積む |
| 16〜31 | 一時変数を積む |
| 32〜63 | リテラルを積む |
| 64〜 | リテラルの指す変数を積む |
| 112 | 今の起動記録（thisContext） |
| 113 | self |
| 120〜127 | 定数（125 が nil） |
| 128 | 代入して捨てる（stopop） |
| 129 | 代入する |
| 130 | 捨てる |
| 131 | 値を返す |
| 144〜151 | 短いジャンプ |
| 152〜159 | 短い条件ジャンプ（偽なら飛ぶ） |
| 160〜175 | 2 バイトのジャンプと条件ジャンプ |
| 176〜207 | よく使うセレクター（+ - < > ≤ ≥ = ≠ * / など） |
| 208〜 | リテラルのセレクターを送る |

bootstrap.st の Context クラスは、新しい系の起動記録の形を定義しています。送り手（sender）、受け手（receiver）、メソッドを見つけたクラス（mclass）、メソッド（method）、一時変数とスタックの入れ物（tempframe）、実行の位置（pc）、スタックの頂上（stackptr）です。メソッド thisop は、pc の位置の 1 バイトを読み、0320（208）以上ならリテラルのセレクター、0260（176）以上なら特別な演算として名前を返します。

## 4.4 実行はできない

バイトコードを実行する仕組みは、イメージにもディスクにもありません。simulate.ft は空で、Context の実行（eval）は「primitive: 30」とあるだけです。Smalltalk-74 自身のインタープリターは Nova の機械語で、Smalltalk-72 と同じく、コードの語の列を読んでいく作りです（ooze.sv の中の名前の一覧 smalltalk.syms にある部品は、EVAL、READ、GTOK、FECH、AREC、FASTMESS などに、OOZE（OOZMAN、LOK、ULOK など）と BitBlt（BBLT）が加わったもので、バイトコードを読む部品は見当たりません）。Smalltalk-74 は RAM に置くマイクロコードも使いません。

試せるのは、コンパイルと、その結果を逆コンパイルで読み返すことまでです。

## 4.5 何が変わろうとしていたか

コンパイラーと bootstrap.st を読むと、Smalltalk-74 から Smalltalk-76 への転換の方向が見えます。

- **メッセージ**：Smalltalk-72/74 では、受け手がメッセージの流れを読みます（: ⦂ ∢）。受け手が何語読むかは、実行してみるまで決まりません。Smalltalk-76 では、セレクターと引数の数が書いたときに決まります（`double: n` のようなキーワードのメッセージ）。だからコンパイルできます。
- **メソッド**：Smalltalk-74 のメソッドは語の列のまま読まれます。Smalltalk-76 では、メッセージの辞書の中身がバイトコードになります。
- **クラス**：Smalltalk-76 では、クラスに親のクラス（subclassof:）があり、メソッドを受け継ぎます。
- **起動記録**：Smalltalk-74 の arec は、Smalltalk-76 の Context（thisContext）になります。起動記録をオブジェクトとして扱う考え方は、そのまま受け継がれています。
- **記憶**：OOZE はそのまま使われ、オブジェクトの形だけを新しい系に合わせて書き出します（vmemwriter など）。

---

## 付録 A 壊れた menu と、その直し方

保存されたままの ooze.sv では、menu が壊れています。項目を指しても、別の項目が反応します。Ingalls の論文の付録 A.2 によれば、これは再開するたびに起きる不具合で、Ingalls はウインドウの中に menu を作り直す行を見つけ、壊れた menu から注意深く do it して直しました。st74fix.state は、同じ行を同じように実行して直したものです。

1. command.central を RED でクリックし、`clearscreen` の語を RED でドラッグして選びます。
2. 次の行を打ちます（command.central にもともとある行と同じで、userpeditor.ft の editmenu の定義と同じものです）。この手引きからコピーして Alt+V で貼り付けても構いません。
   ```
   peditor evals (☞editmenu ← menu 'undo
   copy
   paste
   cut
   do it
   (...)
   open
   include' 1.)
   ```
3. ESC で、打った行を選びます。
4. ウインドウの中で YELLOW を押したままにします。menu の右に黒い四角が出ます。壊れた menu では、マウスが menu の中にあると判断される範囲が、項目の右にずれているためです。
5. その黒い四角にマウスを入れ、上下に動かします。項目が一つずつ反転します。**paste** が反転したところでボタンを放すと、二つ下の **do it** が実行されます。

直したあとは、menu を開くとマウスの下の項目が正しく反転します。st74fix.state では、直しの行の上に `clearscreen` を打ち戻して選んであります（ウインドウがその行から下で描き直され、壊れた menu の絵もほぼ消えます）。そのまま打てば、選んだ `clearscreen` が打った式に置き換わります。

## 付録 B Swat と ULOK+11

保存されたままの ooze.sv では、操作の順によって、デバッガー Swat の画面に変わり「Break at ULOK+11」と出ることがあります。OOZE がロックを外そうとしたオブジェクトが、ロックの表に見つからなかったときに止まる所です。Executive から Swat を起こすと、1977 年に同じ所で止まった記録が表示されます。st74fix.state では、この原因を直してあります。

**原因**：OOZE は、メモリが足りなくなるとオブジェクトを寄せて詰めます。そのとき、ロックされたオブジェクト（インタープリターが番地をじかに握っているもの）は動かしてはいけません。ロックの表には、ロックされたオブジェクトのメモリ番地が入っています。詰める処理は、表を番地の順に並べ替えてから、メモリの塊を番地の順にたどり、表の次の項目が塊の番地（またはその次の語）と一致したときだけ、その塊を動かさずに残します。表の中の位置は、一致したときにしか進みません。ところが、保存された ooze.sv のロックの表には、どの塊の先頭でもない番地（105543。大きな塊の途中）が入っています。詰める処理がここまで来ると表の位置が止まり、その先にあるロックされた塊が動かされます。後でそのロックを外そうとすると、表には古い番地しかないので、ULOK+11 で止まります。

**直し**：setup は、ooze.sv を再開した直後に、この判定の機械語（番地 013022〜013031 の 8 語のうち 5 語）をメモリの上で書き換えてから、st74fix.state を保存します。ooze.sv のファイルは変えません。新しい判定では、表の次の項目が塊の番地の次の語以下なら、塊を残して表の位置を進めます。どの塊とも一致しない項目があっても、塊を一つ余分に残すだけで、先へ進めます。書き換える語と元の語は、setup/make.rb の ST74_PATCH に書いてあります。

altorb では、直す前は、足し算とタートルの後に「記事と小切手」を実行すると ULOK+11 で止まる場合がありました。直したあとは、同じ操作で止まらずに記事と小切手が描かれました。足し算・タートル・記事と小切手を取り混ぜて 9 回実行しても止まりませんでした。

以前の setup で作った st74fix.state には、この直しが入っていません。st74.dsk、st74fix.state、st74fix.state.dsk を消してから、setup を st74 でもう一度実行してください。

## 付録 C この手引きの書き方

メモリの中のコードは、Smalltalk-74 の中に小さな調べるためのメソッドを足し、クラスごとの変数の表とメッセージの辞書を Smalltalk-74 自身に文字にさせて、ファイルに書き出して読みました。メッセージの辞書は、変数の表のすぐ隣のオブジェクトにあります。クラスの一覧は、ooze.sv の中でクラスの本体が決まった並びをしていることから作りました。読み出したのは、組み込みのクラスの辞書と、約 50 のクラス（textwindow、paragraph、textframe、window、peditor、menu、dispframe、stackclimber、Scheduler、picwindow、figwindow、fontwindow、clocksource、file、directory、reader、compiler、genClass など）です。

調べて分かったことは、手引きに入れなかったものや確かめていないことも含めて、根拠とともに [Smalltalk-74 調査ノート](st74_notes_ja.md) に残してあります。

## 出典と謝辞

- ディスク：Humberto Naves さんの [alto_files](https://github.com/hsnaves/alto_files)（disks/fixed/st76boot.dsk）。fetch.rb が、固定したコミットから SHA-256 を照合して取ってきます。
- Smalltalk-74 をこのディスクに見つけ、動かしたのは、Diego Gomez Deck さんたちです。[Interim](https://github.com/DiegoGomezDeck/Interim) で動かせます。altorb は、どのディスクのどのファイルかと、menu の直し方の手がかりを、Interim のリポジトリにある説明（demo の手順など）から得ました。コードは使っていません。
- Alan Kay, "The Early History of Smalltalk", HOPL-II (1993)。messenger については Smalltalk-74 の節、モードのない段落エディターは 1972〜76 年の節。
- Alan Kay, "User Interface: A Personal View", Brenda Laurel 編 *The Art of Human-Computer Interface Design*, Addison-Wesley, 1990, pp. 191–207。週末の段落エディターと Gypsy の話は p. 198。
- B. W. Lampson, "Bravo Manual", 1976 年 2 月 11 日（xeroxparcarchive.computerhistory.org の altodocs）。スクロールと語の選択。
- Gypsy のソース（1975 年 10 月、GSELECT.SR）と "Gypsy Operator's Handbook"（1978 年 5 月 11 日）。ダブルクリックとスクロール。
- SRI-ARC, "Advanced Intellect-Augmentation Techniques"（1970 年 7 月）、"Course Outline: Introduction to the Display On-Line System (DNLS)"（1976 年 2 月）。NLS の Jump。
- Larry Tesler, "A Personal History of Modeless Text Editing and Cut/Copy-Paste", interactions 19(4), 2012。Gypsy とダブルクリック。
- Larry Tesler, "The Smalltalk Environment", BYTE, 1981 年 8 月。置き換えの一つのモード。
- Dan Ingalls, "The Evolution of Smalltalk: From Smalltalk-72 through Squeak", Proc. ACM Program. Lang. 4, HOPL, Article 85 (2020), [doi:10.1145/3386335](https://doi.org/10.1145/3386335)。Smalltalk-74 は 4 章、ディスクと menu の直しは付録 A.2。
- Smalltalk-72 の意味論は、SMALLTALK-72 INSTRUCTION MANUAL（1976 年 3 月）によります。
