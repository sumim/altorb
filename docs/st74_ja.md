# Smalltalk-74 の手引き

Smalltalk-74 は、Xerox PARC で Smalltalk-72 の次に使われた Smalltalk です。ほどなく Smalltalk-76 に置き換えられました。Dan Ingalls によれば、救い出された 120 枚のディスクパックのうち、Smalltalk-74 が入っていたのは 1 枚だけでした。2026 年 12 月、Diego Gomez Deck さんたちが、Humberto Naves さんの alto_files にあるディスク st76boot.dsk の ooze.sv が Smalltalk-74 であることに気付き、エミュレーター Interim で動かして公開しました。Diego さんたちは、Ingalls が論文に書いているのと同じウインドウと同じ不具合があることから、その 1 枚と同じディスクだと考えています。altorb はこのディスクを、何も手を加えずにそのまま動かします。

ooze.sv を再開すると、1977 年 10 月 6 日に誰かが保存したままの画面が戻ります。command.central、買い物のメモ（notes）、時計（clock）のウインドウ、Alan Kay の小切手、Scientific American の記事の書き出しです。

Smalltalk-74 の中身については、Dan Ingalls の論文 "The Evolution of Smalltalk: From Smalltalk-72 through Squeak"（HOPL IV、2020 年）の 4 章に詳しく書かれています。Smalltalk-72 から変わった主な点は次のとおりです。

- メッセージを運ぶ messenger が、本物のオブジェクトになりました。Alan Kay は HOPL の論文（1993 年）で、Smalltalk-74 で加わったものとして、本物の messenger オブジェクトと、クラスごとのメッセージの辞書を挙げています。messenger は Smalltalk-72 では一般化した起動記録（activation record）のようなもので、送り手（SENDER）を結び付けることで、受け手が相手に応じて扱いを変えられる、と Kay は説明しています。Ingalls も、起動記録が本物のクラスのインスタンスになったと書いています。altorb で確かめると、Smalltalk-72 と同じく `AREC` で今の起動記録が取り出せ、`(AREC is arec) print` は true、`(arec is class) print` も true になります。機械語のインタープリターの名前にも、arec のメッセージの辞書（ARDICT）と、その処理（AREV など）があります。動いている系でその辞書を読み出すと、arec が答えるのは Nextval・Nextok・Nextpeek・Peek・evaluate・Return（どれも機械語のプリミティブ）と、⒮・is・Sfordbug（Smalltalk で書かれたメソッド）でした。名前から見て、Nextval は値を受け取る :、Nextok は語をそのまま受け取る ⦂、Return は返す ⇑ に当たり、Nextpeek と Peek は、メッセージをのぞく ⚿ や ∢ に当たるものと考えられます（どれがどれかは確かめていません）。Smalltalk-72 ではインタープリターがじかに扱っていたメッセージの受け取りを、Smalltalk-74 では起動記録が自分のメッセージとして受け持っているようです。⒮ は Smalltalk-72 と同じく、次の語を受け手の文脈で評価します（← が続けば代入します）。
- クラスが本物のオブジェクトになりました（Smalltalk-72 のクラスはそうではありませんでした）。ファイルに置いたクラスのメソッドを一つずつ、数秒で書き換えて定義し直せるようになりました。
- OOZE（Ted Kaehler と Dan Ingalls）が、オブジェクトをディスクに置いて必要な分だけ主記憶に呼び込みます。Alto の約 30K バイトで、1M バイトを超えるデータを扱えました。
- BitBlt（Dan Ingalls）が、画面の点の塊を動かすさまざまな処理を一つにまとめました。
- テキストのウインドウで、マウスで範囲を選び、見たとおりに編集できるようになりました。

Ingalls は Smalltalk-74 を「いちばん遅い Smalltalk」と呼んでいます。後継の Smalltalk-76 は Smalltalk-74 の上で模擬しながら作られ、それが Smalltalk-74 の役目を終わらせました。

## 1. 用意

`ruby setup/setup.rb st74` で、次の二つができます（st76boot.dsk がなければ先に取ってきます）。

| ファイル | 中身 |
|---|---|
| st74.dsk | st76boot.dsk の写し。手を加えていません |
| st74fix.state（と st74fix.state.dsk） | ooze.sv を再開して menu を直した直後の Alto。OOZE の不具合も一つ直してあります（6 節） |

Smalltalk-74 は Alto II XM でしか動きません（素の Alto II では Swat に落ちます）。st74fix.state には XM であることも入っています。

## 2. 起動

ふつうは直した状態から始めます。

```
ruby altorb.rb --state st74fix.state --clock-year 1977
```

`--clock-year 1977` は、左下の時計に日付を出すためのものです（3 節「時計」）。

終えるとき、ディスクの変更は st74fix.dsk に書き出されます。st74fix.state から始め直せば、いつでも 1977 年の画面に戻れます。

保存されたままの姿（menu が壊れている状態）から始めるときは、次のようにします。

```
ruby altorb.rb st74.dsk --xm --cmd "resume ooze.sv"
```

Smalltalk-74 は遅いので、spinel/altospin で動かすと快適です。CRuby では、ボタンを押してから応えるまでに数秒かかることがあります。

## 3. 操作

- マウスの左ボタンが RED、右ボタンが YELLOW、中ボタンが BLUE です（altorb の既定）。
- **RED**：ウインドウを選んで前に出す。文字をクリックするとそこに挿入点が来て、ドラッグすると範囲を選びます。
- **キーを打つ**：選んだ範囲が、打った文字に置き換わります。マウスはそのウインドウの中に置いておきます。
- **ESC**：いま打った文字を選びます。
- **YELLOW を押したまま**：menu（undo copy paste cut do it (...) open include）が出ます。言葉の上で放すと、それを実行します。do it は、選んだ範囲を Smalltalk の式として実行します。
- menu は、前に選んだ項目がマウスの位置に来るように開きます（st74fix.state で最初に開いたときは undo）。続けて do it するときは、開いたその場で放せば済みます。
- ボタンは少し長めに押してください。オブジェクトをディスクから呼び込む間、応えが遅れます。

記号は次のキーで打ちます。

| 記号 | キー |
|---|---|
| ← | ← キー（PC の左カーソルキーが、Alto の矢印キーになります。Shift+- では別の字になります） |
| ☞ | `"`（Shift+'） |
| ⇒ | `?`（Shift+/） |
| タートル（笑顔の記号） | `@`（Shift+2） |

Alt+V（Mac は Cmd+V、または Shift+Insert）で、クリップボードの文を打ち込めます。← や ☞ のような記号もそのまま貼り付けられ、改行は Return として打たれます。

**時計**：左下の clock ウインドウは、OS の時計を読んで曜日・日付・時刻を出します。ウインドウの中をクリックすると描き直されます。OS は本来、起動時にネットワークの時刻サーバーから時刻を取りますが、altorb にはネットワークが無いので、そのままでは 1901 年 1 月 1 日から進むだけです。一方、時計のプログラム（userclock.ft）は年を 1977 で決め打ちしていて、1977 年の範囲を外れると日付の代わりに「Date not set」と出します。そこで `--clock-year 1977` を付けて起動すると、OS の時計を、今日の月日と今の時刻を 1977 年にしたものに合わせます。曜日は 1977 年のその日の曜日です（1977 年に無い 2 月 29 日は 28 日にします）。Executive で `SetTime` を使っても時計は合わせられます（日付と時刻の間は `01/01/77,1234` のように `,` でつなぎます。空白を打つとそこで入力が終わります）。ただ、st74fix.state は Executive を通らずに始まるので、このオプションを使います。setup 直後の画面に出ている October 6, 1977 は、1977 年に保存されたときの表示が残っているものです。

## 4. 試せること

どれも、command.central の中で式を打ち、ESC で選び、YELLOW の menu から do it で実行します。

- **足し算**：`disp clear. cr. (3+4) print.` 画面の上の方に 7 が出ます。
- **タートル**：`@ wide 1. for i to 100 do (@ go i*3 turn 89)` ウインドウの上に渦巻きを描きます。
- **記事と小切手**：`@ erase. showsa showcheck` command.central にもともとある行です。画面を消して、Scientific American の記事と Alan Kay の小切手を描き直します。

## 5. 壊れた menu と、その直し方

保存されたままの ooze.sv では、menu が壊れています。言葉を指しても、別の所が応えます。Ingalls の論文の付録 A.2 によれば、これは再開するたびに起きる不具合で、Ingalls はウインドウの中に menu を作り直す行を見つけ、壊れた menu から注意深く do it して直しました。st74fix.state は、同じ行を同じように実行して直したものです。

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
4. ウインドウの中で YELLOW を押したままにします。menu の右に黒い四角が出ます。壊れた menu では、マウスが menu の中にあると判断される範囲が、言葉の右にずれているためです。
5. その黒い四角にマウスを入れ、上下に動かします。言葉が一つずつ反転します。**paste** が反転したところで放すと、二つ下の **do it** が実行されます。

直したあとは、menu を開くと反転が正しく言葉の上に出ます。st74fix.state では、直しの行の上に `clearscreen` を打ち戻して選んであります（ウインドウがその行から下で描き直され、壊れた menu の絵もほぼ消えます）。そのまま打てば、選んだ `clearscreen` が打った式に置き換わります。直した menu を最初に開くと、先頭の undo がマウスの位置に来ます。do it はその四つ下です。

## 6. Swat と ULOK+11

保存されたままの ooze.sv では、操作の順によって、デバッガー Swat の画面に変わり「Break at ULOK+11」と出ることがあります。OOZE がロックを外そうとしたオブジェクトが、ロックの表に見つからなかったときに止まる所です。ディスクに残っている 1977 年の Swat の記録にも同じ止まり方があります。st74fix.state では、この原因を直してあります。

**原因**：OOZE は、メモリが足りなくなるとオブジェクトを寄せて詰めます。そのとき、ロックされたオブジェクト（インタープリターが番地をじかに握っているもの）は動かしてはいけません。ロックの表には、ロックされたオブジェクトのメモリ番地が入っています。詰める処理は、表を番地の順に並べ替えてから、メモリの塊を番地の順にたどり、表の次の項目が塊の番地（またはその次の語）と一致したときだけ、その塊を動かさずに残します。表の中の位置は、一致したときにしか進みません。ところが、保存された ooze.sv のロックの表には、どの塊の先頭でもない番地（105543。大きな塊の途中）が入っています。詰める処理がここまで来ると表の位置が止まり、その先にあるロックされた塊が動かされます。後でそのロックを外そうとすると、表には古い番地しかないので、ULOK+11 で止まります。

**直し**：setup は、ooze.sv を再開した直後に、この判定の機械語（番地 013022〜013031 の 8 語のうち 5 語）をメモリの上で書き換えてから、st74fix.state を保存します。ooze.sv のファイルは変えません。新しい判定では、表の次の項目が塊の番地の次の語以下なら、塊を残して表の位置を進めます。どの塊とも一致しない項目があっても、塊を一つ余分に残すだけで、先へ進めます。書き換える語と元の語は、setup/make.rb の ST74_PATCH に書いてあります。

altorb では、直す前は、足し算とタートルの後に「記事と小切手」を実行すると ULOK+11 で止まる場合がありました。直したあとは、同じ操作で止まらずに記事と小切手が描かれました。足し算・タートル・記事と小切手を取り混ぜて 9 回実行しても止まりませんでした。

以前の setup で作った st74fix.state には、この直しが入っていません。st74.dsk、st74fix.state、st74fix.state.dsk を消してから、setup を st74 でもう一度実行してください。

## 7. ディスクに残る Smalltalk-76 への道

Ingalls の論文によれば、Smalltalk-76 は、動いている Smalltalk-74 の中で丸ごと組み立てられ、コンパイラーも Smalltalk-74 で書かれました。論文は、このディスクに Smalltalk-76 の模擬の断片が入っているとも書いています。実際、ディスクには次のファイルがあります。

- **bootstrap.st と bootstrap2.st**：「The New Improved SMALLTALK System Definition」、1977 年 6 月 12 日、<INGALLS>bootstrap.st。`Class new title: 'Object'; subclassof: nil` のように、Smalltalk-76 の書き方でクラスを定義しています。bootstrap2.st には、読み取り（Reader）とコンパイラー（Compiler）があります。
- **compiler.ft**：Smalltalk-74 の書き方で書かれたコンパイラー。命令の種類ごとの番号の表を持っています（instcode 0、tempcode 16、litcode 32、liticode 64、areccode 112、selfcode 113、constcode 120、nilcode 125、popcode 130、returncode 131、shortjmp 144、jmpcode 160、minopcode 176、opcode 208 など）。バイトコードを作るコンパイラーです。
- **comext.ft**：Ted Kaehler の拡張。「ugly print of bytecodes」と題した、バイトコードの逆コンパイラー（decompile）の下書きがあります。
- **vmemwriter.ft、zone.ft、oopspy.ft、newPM.ft**：オブジェクトの表やゾーンを扱い、新しい系のイメージをディスクに書き出すための道具のようです。
- **simulate.ft**：bootstrap.st は「完全な模擬器が simulate.ft にある」と書いていますが、このディスクの simulate.ft は名前だけで、中身は空（0 バイト）です。

bootstrap.st の Context クラスは、Smalltalk-76 の起動記録の形をそのまま定義しています。送り手（sender）、受け手（receiver）、メソッドを見つけたクラス（mclass）、符号化したメソッド（method）、一時変数とスタックの入れ物（tempframe）、実行の位置（pc）、スタックの頂上（stackptr）です。メソッド thisop は、pc の位置の 1 バイトを読み、0320 以上ならリテラルのセレクター、0260 以上なら特別な演算（+ - < > = * / など）として名前を返します。compiler.ft の minopcode 176（0260）と opcode 208（0320）に合っています。ただし Context の実行（eval）は「primitive: 30」とあるだけで、実行するのは新しい系の側です。

バイトコードを実行するインタープリターそのものは、見つかりませんでした。

- Smalltalk-74 の書き方の模擬器は、上のとおり simulate.ft が空です。genclass.ft の genContext は、新しい系のイメージを書き出すときのオブジェクトの形を決めているだけです。
- 機械語のインタープリター（ooze.sv の中。smalltalk.syms にその名前の一覧があります）は、Smalltalk-72 と同じ組み立てです。EVAL、READ、GTOK、FECH、AREC、FASTMESS などの部品に、OOZE（OOZMAN、LOK、ULOK など）と BitBlt（BBLT）が加わっています。バイトコードの読み出しや振り分けを思わせる名前はありません。
- Smalltalk-74 は、RAM に置いたマイクロコードを使っていません（altorb で動かして確かめました）。Smalltalk-76 のようにバイトコードをマイクロコードで実行する仕組みもありません。

ooze.sv の中にも、Smalltalk-76 の書き方のコンパイラーのメソッドの文（`code next_ popcode]` など）と、ldcontext、controlop、arithmess、othermess といったコンパイラーの名前が残っています。st76boot.dsk という名前は、Smalltalk-76 を立ち上げる（bootstrap）ためのディスク、という意味だったのかもしれません。

## 8. 出典と謝辞

- ディスク：Humberto Naves さんの [alto_files](https://github.com/hsnaves/alto_files)（disks/fixed/st76boot.dsk）。fetch.rb が、固定したコミットから SHA-256 を照合して取ってきます。
- Smalltalk-74 をこのディスクに見つけ、動かしたのは、Diego Gomez Deck さんたちです。[Interim](https://github.com/DiegoGomezDeck/Interim) で動かせます。altorb は、どのディスクのどのファイルかと、menu の直し方の手がかりを、Interim のリポジトリにある説明（demo の手順など）から得ました。コードは使っていません。
- Alan Kay, "The Early History of Smalltalk", HOPL-II (1993)。messenger については Smalltalk-74 の節。
- Dan Ingalls, "The Evolution of Smalltalk: From Smalltalk-72 through Squeak", Proc. ACM Program. Lang. 4, HOPL, Article 85 (2020), [doi:10.1145/3386335](https://doi.org/10.1145/3386335)。Smalltalk-74 は 4 章、ディスクと menu の直しは付録 A.2。
