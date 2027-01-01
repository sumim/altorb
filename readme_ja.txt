altorb - Ruby で書いた Xerox Alto エミュレーター（Smalltalk-72 / Smalltalk-76 / Smalltalk-80）
================================================================================================

（英語版: readme.txt）

■ これは何か

  Xerox Alto を「Nova 命令の段」で動かす Ruby のエミュレーターです。マイクロコードは書き写さず、
  命令の働きを Ruby で再現しています。当時のディスクイメージをそのまま起動し、1975年の Alto OS、
  Executive、そして本物の SMALLTALK の実行ファイルを動かします。プログラムが制御 RAM に載せる
  マイクロコード（SHAZAM、Smalltalk-80）と、Alto II の ROM の一部の処理だけは、マイクロ命令を一つずつ
  実行します。

  できること:
    ・Smalltalk-72 を動かす。SMALLTALK を animation.dsk にある当時のソースから、altorb が setup/BUILD.CM に
      持つ手順でビルドし（できたものは元の実行ファイルと 1 バイトも違わない）、ALLDEFS から組み立てて
      small.sv に保存し、RESUME で戻る
    ・アニメーション版 SMALLTALK と SHAZAM を動かす（RAMLOAD したマイクロコード）
    ・Alto II XM として Smalltalk-76 を動かす
    ・3K の制御 RAM を持つ Alto II XM として、専用のマイクロコードで Smalltalk-80（1981 年 2 月版）を動かす
    ・COPY、DELETE などの OS の道具を使う（COPY は patch_copy.rb で直してから）
  ここまでの準備は setup/setup.rb が一度に行います（「始め方」）。

  すぐ起動して手軽に試したいとき、手元のフォルダでファイルをやりとりしたいときは、
  おまけの Ruby 版（st72rb/。エミュレーターを使わずに Smalltalk-72 を動かす）が向いています。


■ Xerox Alto とは

  Alto は、1973年に Xerox PARC（パロアルト研究所）で作られたパーソナルコンピューターです。主に
  Chuck Thacker が設計しました。紙 1 枚の大きさのビットマップ画面、マウス、取り外せるディスク、
  Ethernet を一人一台の机に置き、そうした機械が当たり前になる 10 年も前に使われていました。窓と
  マウスで操作するプログラミング環境 Smalltalk は、この上で育ちました。

  始まりについて、Alan Kay が回想しています（The Early History of Smalltalk、1993年）。1972年9月、
  Butler Lampson と Chuck Thacker が Kay に「予算はあるか」と尋ねました。Data General の Nova を
  買うための予算があると答えると、二人は代わりに Kay の小さな機械を作ろうと申し出ます。それぞれの
  望みは、Lampson は安い個人用の PDP-10、Thacker は 10 倍速い Nova、Kay は子ども向けの
  「kiddicomp」でした。Thacker は、機械を丸ごと 3 か月で作れるかという賭けもしていました。

  Alto が Nova のプログラムを動かすのはこのためです。Alto のプロセッサはマイクロコードで動き、
  標準のマイクロコード（「エミュレーター」）が、Data General のミニコン Nova の命令セットを
  実行します。Nova のメモリ・演算・ジャンプの命令はそのままで、Nova の入出力命令の範囲は Alto
  独自の命令（BITBLT など）に使われています。1972年12月の Butler Lampson のメモ「Why Alto」にも、
  Nova の命令を実行するプロセッサと書かれています。Alto OS も BCPL のプログラムも SMALLTALK-72 も、
  この命令でできています。

  altorb は、この段で動きます。ContrAlto のようにマイクロコードを 1 歩ずつ動かすのではなく、
  Nova（と Alto）の命令を 1 つずつ Ruby で直接実行します。速く動くのはそのためです。マイクロコード
  そのものを動かす（ucode.rb）のは、要るときだけです。RAMLOAD で載せたマイクロコード（「アニメーション版
  SMALLTALK と SHAZAM」）と、Alto II XM の Alto II ROM（「Alto II XM と Smalltalk-76」）です。

  ディスク・表示・キーボードなどの装置も同じ考え方です。実機ではマイクロコードのタスクがこなす仕事を、
  そのタスクを動かさずに、結果（セクタの読み書き、表示リストからの画面づくり）だけを直接作ります。
  エミュレーターの言葉でいえば、ContrAlto はマイクロ命令の段まで再現する低レベルエミュレーション
  （サイクル精度に近いもの）、altorb は命令レベルの高レベルエミュレーションで、要るときだけマイクロ
  コードの段に降りるハイブリッド型です。そのぶん ContrAlto ほどの精度はなく、時間の進み方や割り込みの
  タイミングは近い形で作っています。タイミングに頼るソフトでは実機とずれることがありますが、
  Smalltalk-72、SHAZAM、Smalltalk-76 のほか、Executive、Bravo、Swat、ASM・CONCAT・BLDR（Smalltalk-72
  のビルド）、パッチを当てた Copy など、試したサブシステムはひととおり動いています。

■ 要るもの

  ・Ruby 3.0 以降（gem は要りません）
  ・SDL2 のライブラリ（窓を出すときだけ）
      Windows : 同梱の SDL2.dll（x64 版、SDL 2.32.10）をそのまま使います。64 ビットの Ruby で動かしてください
      macOS   : brew install sdl2
      Linux   : sudo apt install libsdl2-2.0-0（Debian・Ubuntu・WSL）、sudo dnf install SDL2（Fedora）など
    見つからないときは、altorb.rb が入れ方を表示して終わります。窓なしの道具（setup/setup.rb、
    autotype.rb、run_headless.rb）は SDL2 なしで動きます。
  ・Alto のマイクロコード ROM とディスクイメージ。同梱していません。setup/setup.rb（中で fetch.rb）が、
    GitHub の Contralto2 の決まったコミットから取ってきて、SHA-256 と照合します（「始め方」）。
  ・あると速いもの: Spinel（Matz の Ruby の AOT コンパイラ）と C コンパイラー。altospin（ネイティブで
    CRuby の約 30 倍速い altorb）と autotype をコンパイルできます（spinel/readme.txt）。
  Python は要りません。


■ 始め方

  1.（おすすめ）先に Spinel を用意しておく

     Spinel（Matz の Ruby の AOT コンパイラ）をビルドして、altorb と同じ階層（altorb の隣の spinel/）か
     PATH の通った所に置きます（「知っておくとよいこと」の計算機で 10 分ほど。spinel/readme.txt）。setup は Spinel を見つけると、
     まず altospin と autotype を自動でコンパイルし（1 分ほど）、そのあとの準備は 30 秒ほどで終わります。
     そのまま速い altospin で遊べます。altospin のコンパイルと実行には SDL2 のライブラリが要るので、
     先に入れておいてください（「必要なもの」。setup は SDL2 を自動では入れません）。SDL2 がなくて
     altospin だけがコンパイルできなかったときも、setup はコンパイルできた autotype で続け、SDL2 の
     入れ方を表示します。入れたあとで sh spinel/build.sh を実行すれば altospin ができます。
     Windows（WSL を使わない場合）や、Spinel のビルドがうまくいかないときは、飛ばしてかまいません。
     CRuby だけで同じことができます（setup に 20 分ほどかかるだけで、できるディスクは 1 バイトも
     違いません）。コンパイルに失敗したときも、setup は CRuby に切り替えて続けます。

  2. setup を実行する（altorb のフォルダで）

       ruby setup/setup.rb

     次を一度に行います。すでにあるファイルは上書きしません。
       ・Contralto2 から ROM と animation.dsk・xmsmall.dsk を、Humberto Naves 氏の alto_files から
         asprstlk.dsk（Smalltalk-80）と st76boot.dsk（Smalltalk-74）を取ってくる（fetch.rb）
       ・st72.dsk と shazam.dsk を作る（どちらも animation.dsk の写し。animation.dsk は書き換えない）:
           st72.dsk       Smalltalk-72。非アニメーション版の SMALLTALK を当時のソースから setup/BUILD.CM で
                          ビルドし、ALLDEFS から組み立てて small.sv に保存。Smalltalk-72 のマニュアルの例
                          （boxes など。「Smalltalk-72 のマニュアルの例」）も入れる
           shazam.dsk     SHAZAM。アニメーション版の SMALLTALK も当時のソースから setup/ABUILD.CM でビルドし
                          （ADISP のソースは直してから。下を参照）、ALLDEFS と SHAZAM を組み立てて
                          asmall.sv に保存
     ビルドでは、要るものだけをアセンブルします。animation.dsk の .BR のうち、いまのソースから ASM で
     作るものとバイト単位で同じもの（41 本。setup/patches.rb の SHIPPED_BR）はそのまま使い、両方を作る
     ときは、先のビルドの .BR を後のビルドでも使います。そのため、Alto で流すのは BUILD.CM・ABUILD.CM
     そのものではなく、setup がそこから DELETE の行（作り直すものは setup が先に消す）と、.BR がすでに
     ある ASM の行を除いて作る SETUP.CM です（ビルドのあとで消します）。できた SMALLTALK は、どちらも
     SHA-256 で照合するので（非アニメーション版は元の実行ファイルと 1 バイトも違わない）、BUILD.CM・
     ABUILD.CM で作るものと同じです。BUILD.CM は st72.dsk に、ABUILD.CM は shazam.dsk に、ビルドし直す
     ときのために残します。
       ・pygmalion.dsk を作る（Pygmalion。David Canfield Smith の博士論文（1975 年）のプログラミング環境）。
         st72.dsk の写しと、論文のリストの転写（pygmalion/source/）から作ります。setup/pygmalion.rb が
         転写を Smalltalk-72 のテキストにして、理由を添えた直しを加えます。PALLDEFS（ALLDEFS から
         清書機能と小数を除いたもの）で組み立ててプログラムを読み込み、二通りに保存します。
         pygmalion.sv はリストどおりの画面で、起動後はファイルなし。pyg620.sv は画面を 64 行短くして、
         ファイルを残したもの。画面のフォント PYGFONT.AL は FONT.0 と st8.al から作ります。場所を空ける
         ため、写しからは small.sv・マニュアルの例・.SR のソースを消します。docs/pygmalion_ja.md を参照
       ・st74.dsk と st74fix.state を作る（Smalltalk-74。1977 年 10 月 6 日に保存されたまま）。st74.dsk は
         st76boot.dsk の写し。st74fix.state は、resume ooze.sv の直後に、壊れた menu を Dan Ingalls と
         同じやり方で直した Alto（Alto II XM）。Swat に落ちる OOZE の不具合も、メモリの上で一つ直す
         （ooze.sv は変えない）。docs/st74_ja.md を参照
       ・xmsmall.dsk44 を作る（Smalltalk-76。xmsmall.dsk を容量が倍の Diablo 44 にした写しで、最初の画面を
         整えて xmsmall.boot に保存する。下の「setup の作り方と、その理由」）
       ・st80.dsk44 を作る（Smalltalk-80。asprstlk.dsk を Diablo 44 にした写しで、ほかは変えない。
         asprstlk.dsk のままではイメージを保存する空きがない）
       ・st72rb/ に VMEM・ALLDEFS・st8.al を書き出す（animation.dsk から）
     Alto の上の手順は autotype が打ちます。spinel/autotype がコンパイルしてあればそれを、なければ
     ruby autotype.rb を使います（--ruby で CRuby を使わせることもできる）。
     small.sv は RESUME すると「Welcome to SMALLTALK [May 5]」と出るように、asmall.sv は RESUME すると
     init が走って「SHAZAM at your service」と出るように保存します。

     SHAZAM について: animation.dsk の SHAZAM は、そのままでは altorb の上で init まで動きません。
     setup は次を加えます。史実どおりの再現ではなく、動かして使えることを優先しています。
       ・当時の様子を推し量りながら加えた修正（shazamfix.sm。必須。ほかに、アニメーション版
         SMALLTALK の ADISP のソースの修正（setup/adisp-fix.diff。窓の境界の比較と、窓の上下の範囲を
         戻すところ）、vmem の復元）
       ・いくつかの機能の使い勝手を良くする拡張（shazamtweak.sm。move と select の操作など）
       ・記憶域を空けるため、ALLDEFS からエディター（edit・fix）と classprint〜showev（show）を除いた
         AALLDEFS で組み立てる（SHAZAM の狭い文字の窓では、これらはすぐ流れて使い物にならないため。
         ALLDEFS のままより約 2000 語空く。filout も showev を使うので、SHAZAM では使えない）
     拡張を使いたくないときは --no-tweak で外せます。

     一部だけ作る: 名前を並べる（st72・shazam・pygmalion・st74・st76・st80・st72rb）。取ってくるものもそれに合わせて減ります
       ruby setup/setup.rb shazam          SHAZAM だけ
       ruby setup/setup.rb st72 st76       Smalltalk-72 と Smalltalk-76
     ネットワークに出られないときは、Contralto2 か ContrAlto の ROM フォルダをここにコピーし（構成は
     同じ: AltoI/・AltoII/・ACSOURCE.NEW）、ディスクは Contralto2 の Contralto/Disks フォルダから
     ここへコピーしてから setup を実行してください（あるものは取りに行きません）。

  3. 動かす（ruby altorb.rb の代わりに spinel/altospin でも同じ）

     Smalltalk-72:
       ruby altorb.rb st72.dsk --cmd "RESUME SMALL.SV"
     「Welcome to SMALLTALK」の窓に 3+4 と打って ↓ キー（doit）で 7。

     SHAZAM:
       ruby altorb.rb shazam.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" --cmd "RESUME ASMALL.SV"
     init がひとりでに走り、下の文字の窓に「SHAZAM at your service」と出ます。マウスをそこに置いて
     movie 5 ↓、名前（例: ball）↓ で、左に movie 窓が出ます。実機の速さで動きます（F11 で全速）。

     Pygmalion:
       ruby altorb.rb pygmalion.dsk --cmd "RESUME PYGMALION.SV"      （または PYG620.SV）
     Pygmalion 自身の初期化が走り、menu とウインドウが描かれます（docs/pygmalion_ja.md）。

     Smalltalk-74:
       ruby altorb.rb --state st74fix.state --clock-year 1977
     1977 年 10 月 6 日の画面が、menu を直した状態で戻ります（docs/st74_ja.md。保存されたままの、menu が
     壊れた画面からなら ruby altorb.rb st74.dsk --xm --cmd "resume ooze.sv"）。

     Smalltalk-76:
       ruby altorb.rb xmsmall.dsk44 --cmd "resume xmsmall.boot"
     （CRuby では実機の半分ほどの速さです。spinel/altospin がおすすめ。「Alto II XM と Smalltalk-76」）

     Smalltalk-80:
       spinel/altospin st80.dsk44 --cmd @load.cm@
     （@load.cm@ で、Smalltalk-80 のマイクロコードを載せる fillram と、d80load alto.im を続けて実行します。
     Smalltalk-80 はほとんどマイクロコードの中で動くので、CRuby では実機の 12 分の 1 ほどの速さにしか
     なりません。spinel/altospin を使ってください。「3K の制御 RAM と Smalltalk-80」）

     st72rb（おまけ。エミュレーターなしの Smalltalk-72）:
       cd st72rb
       ruby run_st72.rb VMEM ALLDEFS st8.al

     日付を聞く 1975 年の OS（st72.dsk・shazam.dsk）には、今の時刻を自動で打ちます（xmsmall.dsk44 の
     新しい OS は聞かないので打たない）。--cmd を付けなければ Executive で止まるので、自分で打てます。
     自動で打ち終わるまでは、キーとマウスを受け付けず、窓のタイトルに「please wait」と出ます。


■ setup の作り方と、その理由

  ・ディスクを 2 枚に分ける（st72.dsk と shazam.dsk）
      1 枚の Diablo 31 には、保存した世界（.sv、257 ページ）を 2 つと、それぞれの SMALLTALK を置く余裕が
      ほとんどありません。分けておけば、どちらも数百ページ空き、自分の世界を別の名前で保存したり、
      SHAZAM のムービーをためたりできます。アニメーション版の実行ファイルも、元の名前 SMALLTALK のままで
      置けるので、当時の手順（RAMLOAD のあと SMALLTALK、RESUME ASMALL.SV）がそのまま通じます。

  ・SMALLTALK は 2 つとも当時のソースからビルドする
      実行ファイルとソースが食い違わないようにするためです。直す必要があるところ（ADISP）はソースを直し、
      その差分（setup/adisp-fix.diff）だけを持っています。直す前のソースでビルドすると animation.dsk の
      SMALLTALK と 1 バイトも違わないものができることを確かめてあるので、直したところ以外は元のままだと
      言えます。非アニメーション版も、元の実行ファイルと 1 バイトも違いません。setup は、できた実行ファイルを
      毎回 SHA-256 で照合します。

  ・アセンブルは要るものだけにする
      animation.dsk には、ビルドの途中でできる .BR ファイルが残っています。そのうち 41 本は、いまのソースから
      ASM で作るものとバイト単位で同じなので（setup/patches.rb の SHIPPED_BR。照合してから使う）、そのまま
      使います。残りは少しずつ違うので消して作り直します。両方のディスクを作るときは、先のビルドの .BR を
      後のビルドでも使います（共通のモジュールは、どちらのビルドでも同じバイトになる）。結果は全部
      アセンブルしたときと同じで、CRuby で 10 分ほどに収まります。

  ・SHAZAM は AALLDEFS で組み立てる
      SHAZAM の文字の窓は狭く、エディター（edit・fix）や show の表示はすぐ流れて使い物になりません。
      これらを除いた AALLDEFS で組み立てると、記憶域が約 2000 語多く空き、メニューやファイルの処理で
      記憶域が足りなくなるのを防げます。代わりに filout も使えません（作品は SHAZAM の movieout で残す）。

  ・Smalltalk-72 のマニュアルの例を st72.dsk に入れる
      マニュアルの filin の行（filin 'boxes' など）が、そのまま通るようにするためです。

  ・Smalltalk-76 の最初の画面を整えて保存する
      xmsmall.boot をそのまま再開すると、窓の枠だけが描かれて中身は空のまま、作業領域（UserView workspace）は
      ブラウザーと重なり、対話の窓には前の人の操作が残っています。setup は、作業領域を右半分に広げて
      （題の札は画面の外）冒頭の XEROX が上端近くに来るまで送り、ブラウザーは何も選んでいない一覧を出し、
      メソッドのソースをネットワーク上の Phylum ではなくディスク上の Smalltalk.Sources.5.5k から読むように
      切り替えて（イメージのワークスペースにある手順のとおり。切り替えないとブラウザには逆コンパイルした
      形しか出ない）、対話の窓で user quit して xmsmall.boot に保存します。quit のあとに書いた式は再開のたびに実行される
      ので、そこで窓を下から順に描き直し（Smalltalk-76 の窓の show は枠しか描かない）、
      user releaseMessage で対話の窓を「Welcome to Smalltalk」に戻しています。最後の user restart は、
      対話の窓での評価を打ち切って、式の値（nil）が対話の窓に出ないようにするためです（起動時と同じく
      user run からやり直す）。Diablo 44 にするのは、
      xmsmall.dsk（Diablo 31）には新しいファイルを置く余地がほとんどないからです（元のパックの空きページの
      表は 1 ページしか空いていないと言い、実際にも数百ページ。Diablo 44 にすると約 6000 ページ空く）。

  ・マウスのボタンは 左＝赤、右＝黄、中＝青 にする
      黄ボタンは選んだものに対するメニュー（Smalltalk-76 の doit など）で、いまのマウスの右クリックに
      当たります。青は窓そのものの操作（移動・枠・閉じる）なので、押しにくい中ボタンに回しました。
      中ボタンのないマウスでは、Alt（Mac は Cmd）を押しながら右クリックで中ボタン（青）になります。
      Alto のとおり（左＝赤、中＝黄、右＝青）にしたいときは --buttons alto。

  ・元のファイルは書き換えない
      animation.dsk と xmsmall.dsk は写しを作って使い、AALLDEFS・adisp.sr の修正版などは setup がその場で作ります
      （Xerox のファイルは同梱しない）。同じものからは、CRuby でも Spinel でも同じディスクができます。


■ 入っているもの

  altorb.rb         起動する本体（SDL2 の窓）
  setup/            setup.rb（「始め方」）と、それが使うもの
                      make.rb          ディスクごとの手順（spinel/setupspin.rb と共用）
                      patches.rb       animation.dsk の写しに当てる修正（VMEM・adisp.sr・AALLDEFS・.BR）
                      adisp-fix.diff   ADISP のソース（adisp.sr）への修正。差分だけを持つ
                      shazammenus.rb   SHAZAM のメニューの絵を shazammenus.txt から作る
                      shazammenus.txt  メニューの絵（点を直して setup を実行し直すと反映される）
                      shazamfix.sm     SHAZAM に必須の修正（これがないと init が通らない）
                      shazamtweak.sm   SHAZAM の使い勝手を良くする拡張（既定で読み込む。--no-tweak で外す）
                      pygmalion.rb     Pygmalion: 転写から Smalltalk-72 のテキストへ、直し（理由つき）、
                                       PALLDEFS と PYGFONT.AL
                      pygenv.txt       Pygmalion のまわり（turtle の言葉、起動、nofiles）
                      pygfactorial.txt 階乗の例（論文に印刷されたコード）
                      BUILD.CM         非アニメーション版 SMALLTALK のビルドの手順（animation.dsk にはない）
                      ABUILD.CM        アニメーション版 SMALLTALK のビルドの手順（同上）
  docs/             マニュアル（日本語版と英語版。図は docs/img/。GitHub やエディターのプレビューで図ごと読める）
                      st72_ja.md / st72.md      Smalltalk-72
                      st76_ja.md / st76.md      Smalltalk-76
                      st80_ja.md / st80.md      Smalltalk-80
                      shazam_ja.md / shazam.md  SHAZAM
                      pygmalion_ja.md / pygmalion.md  Pygmalion
                      st74_ja.md / st74.md  Smalltalk-74
  pygmalion/source/ Pygmalion のリストの転写（受け取ったまま。中の README.md を参照）
  st72samples/      Smalltalk-72 のマニュアルの例（「Smalltalk-72 のマニュアルの例」）
  st72text.rb       PC で書いた Smalltalk-72 のプログラムを Alto の文字に変える（とその逆）
  fetch.rb          ROM とディスクを取ってくる（animation.dsk・xmsmall.dsk は Contralto2 から、
                    asprstlk.dsk は Humberto Naves 氏の alto_files から）。使う一覧は fetch_list.rb
  autotype.rb       手順を窓なしで打ち込み、ディスクに書く。CRuby でも Spinel でも動く
                    （仕事そのものは alto_autotype.rb の AutoType.run）
  run_headless.rb   窓なしで動かす試験用
  altofs.rb         ディスクイメージの中のファイルを出し入れする
  patch_copy.rb     ディスク上の COPY. の不具合を直す
  alto.rb           Alto 本体（Nova 命令、ディスク、表示、割り込み、時計）
  alto_screen.rb    画面を窓に描く
  alto_kbd.rb       Alto のキーボードの配置
  alto_typist.rb    打鍵の自動化（altorb・altospin・autotype で共用）
  alto_view.rb      窓・キー・マウス
  sdl_view.rb       SDL2 の呼び出し
  SDL2.dll          Windows 用の SDL2（x64、2.32.10。README-SDL2.txt）
  alto_display.rb   ビットマップと PNG
  alto_text.rb      Alto の文字と UTF-8 の読みやすい記号の相互変換
  snap.rb           状態の保存・読み戻し（.snap。CRuby 専用の Marshal 形式）
  core_state.rb     状態ファイル（.state）の読み書き。CRuby 版と Spinel 版で共通
  disasm.rb         逆アセンブラ（調べもの用）
  ucode.rb          マイクロコードの段の実行（RAMLOAD したマイクロコードと Alto II の ROM 用。Contralto2 の CPU の書き写し）
  urom.rb           マイクロコード ROM を読む（Alto I と Alto II）
  udis.rb           マイクロ命令の逆アセンブラ（調べもの用。ruby udis.rb ram.bin 0 1777）
  hle_anim.rb       NLRGCODE の TRANS・GLUE・VORK・VSTORE を Ruby で直接行う
  hle_check.rb      hle_anim.rb をマイクロコードの実行と突き合わせる（調べもの用）
  xm_check.rb       Alto II XM で、Nova の段と Alto II の ROM のマイクロコードを 1 命令ずつ突き合わせる（調べもの用）
  spinel/           Spinel（AOT 版 Ruby）でコンパイルするネイティブ版（spinel/readme.txt）
  st72rb/           おまけ: エミュレーターを使わずに Smalltalk-72 を Ruby で動かす（st72rb/readme_ja.txt）
  android/          altorb の Android 版（altospin をアプリにしたもの。setup も中に持つ。android/readme_ja.txt）


■ ほかの使い方

  ・Executive だけ使う

       ruby altorb.rb st72.dsk

     日付は自動で入ります（1975 年の OS のとき）。? と打って Enter でファイルの一覧が出ます（More?? と出たら何かキーを押す）。
     Executive に組み込まれている命令は ?・TYPE・DELETE・DIAGNOSE・VERSION だけで、
     それ以外はディスク上のプログラム（SMALLTALK、ASM、BRAVO、COPY など）の名前を打って起動します。

  ・ALLDEFS から自分で組み立てる（setup が small.sv を作るときにしていることと同じ）

       ruby altorb.rb st72.dsk --cmd SMALLTALK

     SMALLTALK が起動したら（まだ OS の画面のまま）、次を 1 行ずつ打って Enter:

       to filin x (:x. CODE 16)
       filin "ALLDEFS

     ALLDEFS が流れ終わって止まったら:

       junta

     junta の前は OS の一行読みなので、行の終わりは Enter（RETURN）です。
     junta の後は Smalltalk の読み取りになり、doit は ↓ キー（LF）です。

     setup と同じように保存するなら（↓ で）:

       disp clear. disp ← version. file 'small.sv' save.

     version には「Welcome to SMALLTALK [May 5]」が入っています。最後のピリオドで、RESUME したときの
     save の値（false）を出さないようにしています。

  ・窓を 2 倍の大きさで開く

       ruby altorb.rb st72.dsk --cmd "RESUME SMALL.SV" --scale 2


■ オプション

  ruby altorb.rb [DISK] [オプション]

    DISK                  ディスクイメージ（既定 st72.dsk）
    --snap FILE           保存しておいた状態（.snap）から始める
    --state FILE          状態ファイル（.state）から始める。Spinel 版と同じ形式
    --cmd "命令"          起動したあと Executive に打つ命令。何度でも書ける
                          （2 つ目からは前の命令の約 3000 万命令後に打つ。RAMLOAD の再起動を待つため）
                          打ち終わるまでは、キーとマウスを受け付けない（窓のタイトルに please wait と出る）
    --clock-year YEAR     --state（または --snap）で始めるとき、OS の時計を今の時刻にする。年は YEAR に
                          する。OS は時刻をネットワークから取るが、altorb にはネットワークが無いため。
                          Smalltalk-74 の時計は 1977 年しか扱えない（--clock-year 1977）
    --date "mm/dd hhmm"   起動時に打つ日付（既定は今の時刻）。日付を聞くのは 1975 年の OS（st72.dsk・
                          shazam.dsk）だけなので、ほかの OS には打たない（--date を書けば打つ）
    --buttons alto        マウスのボタンを Alto の並び（左＝赤、中＝黄、右＝青）にする
    --scale N             窓の倍率（既定 1）。窓の大きさは後から変えられ、最大化・全画面にも
                          できる。画面は縦横比を保った整数倍（1 倍・2 倍…）で窓の中央に描き、
                          余りは黒
    --no-save             終わるとき、ディスクへ書き戻さない
    --full-speed          全速（このコンピューターで出せるだけの速さ）で始める。既定は実機の速さ
                          （毎秒 60 フィールド）。どちらでも F11 で切り替えられる。日付と --cmd を
                          打っているあいだは、いつも全速
    --xm                  Alto II XM として動かす（新しい OS なら自動。「Alto II XM と Smalltalk-76」）
    --alto1               ディスクからは Alto II XM と判断されるときでも、Alto I として動かす
    --3k                  Alto II XM に 3K の制御 RAM を持たせる（ディスクに fillRam.run があれば自動。
                          「3K の制御 RAM と Smalltalk-80」）
    --gpu                 GPU のレンダラーで描く（既定は CPU だけ。下の「描画」）
    -h                    使い方を表示する


■ キーとマウス

  PC のキーを Alto のキーの位置へそのまま渡します。キーを読み解くのは SMALLTALK（と OS）自身です。
    ←               Alto の矢印キー（← を打つ）。Shift+← で ↑
    ↓               LF（Smalltalk の doit）
    Enter           RETURN
    F1 / F2 / F3    右端の空きキー（上・中・下）
    Caps Lock / F4  LOCK（押すたびに入れる・切る）
    F5〜F9          5 鍵のキーセット（F5 が左端、F9 が右端。ContrAlto と同じ）
                    Smalltalk からは mem 0177030 で読める（押したキーのビットが 0 になる）
    ESC             Alto の ESC キーとしてそのまま渡す
    Alt+V           クリップボードの文を、キーを順に押す形で打ち込む
                    （Mac は Cmd+V。Shift+Insert でも可。UTF-8 の記号は Alto の文字に戻す。改行は
                    Return、全角の ！ は doit（LF キー）になる。！ の直後の改行は打たない）
    Alt+C / Alt+X   Smalltalk-72 と SHAZAM: 写し取りを始める・終える。写し取りの間は、dispframe に出た文字と
                    文字列（打った文字や結果）を、読みやすい UTF-8 にしてクリップボードへ写す（Mac は Cmd。
                    窓のタイトルに「capturing text」と出る）
                    Smalltalk-76: Alt+C で、そこで最後にコピーまたはカットした文字列（黄ボタンのメニューの
                    copy・cut）を一度だけクリップボードへ写す。Alt+X は何もしない。Alt+V と Alt+C の記号は
                    docs/st76_ja.md の表のもの（↪ ◦ ⇑ など）
    F11             実機の速さ（毎秒 60 フィールド。既定）／全速、を切り替える（抑えている間は
                    窓のタイトルに「real speed (F11: full speed)」と出る。ContrAlto の
                    「Throttle Framerate at 60 fields/sec」に当たる）
    F12             この時点の状態を alto.snap と alto.state（＋ alto.state.dsk）に保存する
                    （--snap alto.snap でも --state alto.state でも続きから。.state は Spinel 版でも読める）
  マウス: 左＝赤、右＝黄、中＝青（Alt＋右クリック、Mac は Cmd＋右クリックでも中＝青）
         --buttons alto で Alto の並び（左＝赤、中＝黄、右＝青）

  Alto のカーソルは、実機（と ContrAlto）と同じく表示のデータに OR して描きます。その行の帯のインクの色
  （ふつうの帯なら黒、白黒反転の帯なら白）で、XOR ではありません。

  注意:
    ・PC の _（Shift+-）は、SMALLTALK では ← ではなく ¯ になります（当時のキーボードどおり）。
      ← は PC の ← キーで打ってください。
    ・写し取りは Smalltalk-72 の表示の処理（DSPCH.SR の DODSP）をたどるので、Smalltalk-76・80 や
      ほかのプログラムでは働きません。


■ 描画（CPU か GPU か）

  ・GPU のレンダラーは環境によって失敗するので、既定では CPU だけで描きます（SDL のソフトウェア・
    レンダラー）。--gpu で GPU のレンダラーを頼みます（使えなければソフトウェアに戻します）。
  ・前に出した画面と同じなら描き直さないので、止まった画面はほとんど CPU を使いません。実機の速さで
    SHAZAM の映画を流したときの計測では、どちらのレンダラーでも描画は CPU 1 コアの約 6% でした。
    全速のときや、毎フレーム変わる画面では GPU のほうが速く、毎秒のフィールド数が --scale 1 で約 4〜9%、
    --scale 2 で 11〜13% 増えます（Mesa の CPU 版 OpenGL との比較。本物の GPU なら少し上回るはず）。
  ・Alto が自分のカーソルを描くので、窓の上ではホストのマウスカーソルを隠します。WSLg（Windows で
    Linux の窓を出す仕組み）では隠す指示が効かないことが知られていて、ホストのカーソルが出たままに
    なります（WSLg の制約です）。


■ 終わるとき・ディスクへの書き戻し

  ・窓を閉じると終わります。
  ・ディスクに書き込みがあれば、DISK のファイルへ書き戻します。最初の一回だけ、元のファイルを
    DISK.bak として残し、そのことを小窓で知らせます。
  ・--no-save で始めたときは、ディスクに書き込みがあれば、やはり書き戻すかを小窓で尋ねます
    （Write back か Discard。Return と Esc は Discard）。
  ・--snap（--state）だけで始めたときは、元の .dsk には触れず、状態に入っているディスクを
    「snap の名前.dsk」に書き出します（例: alto.snap・alto.state なら alto.dsk）。



■ ファイルのやりとり（altofs.rb）

  エミュレーターを閉じてから使ってください（動いている間にディスクイメージを書き換えないこと）。

    ruby altofs.rb st72.dsk ls                     ファイルの一覧
    ruby altofs.rb st72.dsk get ALLDEFS .          ALLDEFS をこのフォルダへ取り出す
    ruby altofs.rb st72.dsk get ALLDEFS out/       out フォルダへ取り出す
    ruby altofs.rb st72.dsk put MY.SM              MY.SM をディスクへ入れる（同じ名前があれば置き換え）
    ruby altofs.rb st72.dsk put local.txt MY.SM    名前を変えて入れる
    ruby altofs.rb st72.dsk rm MY.SM               消す
    ruby altofs.rb st72.dsk mv OLD.SM NEW.SM       名前を変える（ページの場所は変えない）
    ruby altofs.rb st72.dsk df                     空きページ数
    ruby altofs.rb st72.dsk same vmem ovmem        2 つのファイルが同じか比べる
    ruby altofs.rb st72.dsk inplace ov.bin vmem    ファイルの中身を、ディスク上の位置を変えずに
                                                   書き換える（大きさが同じときだけ）
    ruby altofs.rb xmsmall.dsk to44 xmsmall.dsk44  Diablo 31 のパックを Diablo 44 にした写しを作る
                                                   （容量が倍に。空きページの表は作り直す）

  put で書くファイルの日時は今の時刻です（環境変数 SOURCE_DATE_EPOCH があればその時刻）。
  ディスクに入れるテキストは、Alto の文字で改行が CR のものにしてください。
  手元のエディタで、マニュアルと同じ記号（☞ ← ⇒ ⇑ ∢ ☺ ⦂ ⒮ ≤ ≥ ≠ ¯ ? など）を使って書いた
  プログラムは、st72text.rb で変換します。式の終わりの ！（全角）は ↓ キー（doit）になります。
  整数の演算子 ○+ ○* ○- ○/ は、一文字の ⊕ ⊛ ⊖ ⊘ でも書けます（topc はこちらで書き出します）。
  " _ ! % & @ ~ のように Alto では記号として表示される ASCII の文字は、取り違えを防ぐため受け付けません:
    ruby st72text.rb toalto MY.txt MY.SM
    ruby st72text.rb topc MY.SM MY.txt            （取り出したものを読みやすく。逆向き）
  ALLDEFS のようなシステムのファイルを、往復で 1 バイトも変えずに読みやすくするのは alto_text.rb です:
    ruby alto_text.rb ALLDEFS                          → ALLDEFS.disp.txt

  例: 手元で書いたソースを入れて、Smalltalk で読み込む
    ruby st72text.rb toalto MY.txt MY.SM
    ruby altofs.rb st72.dsk put MY.SM
    ruby altorb.rb st72.dsk --cmd "RESUME SMALL.SV"
      （窓の中で）filin 'MY.SM'   ↓

  st72.dsk の空きは 440 ページ、shazam.dsk は 330 ページほどです（SHAZAM のムービーは 1 本 2〜4 ページ、
  世界の保存（.sv）は 257 ページ）。足りなければ、Swat（デバッガー）でしか使わない SMALLTALK.BS・
  SMALLTALK.BM を消せば、60〜80 ページ空きます。


■ Smalltalk-72 のマニュアルの例（st72samples/）

  1976 年の Smalltalk-72 Instruction Manual に載っているプログラムのうち、st72.dsk の 1975 年版で
  動くことを確かめたものです。マニュアル本体は同梱していません。次で読めます:
    https://bitsavers.org/pdf/xerox/smalltalk/Smalltalk-72_Instruction_Manual_Mar76.pdf
  ファイルの名前は、マニュアルの filin の行（filin 'boxes' など）に合わせてあります。中身は UTF-8 の
  テキストで、マニュアルと同じ記号で書いてあります（st72text.rb で Alto の文字に変えられる）。

    boxes         box（joe the box の例。p.17〜23）と square、turtle の place
    added         1975 年版にないもの: point（と mp）、number の max・min、button（番号なしで
                  どれかのボタン）、point を受け取る goto、dispframe の hide・corner・moveto・growto、
                  obset の length、sched。マニュアルに「※ Added」とあるもの。ほかに、小数の表示の直し
                  （元の fprint は 0.1 を 0.0: と出す。10 のべき乗ちょうどで桁を 1 つ数え違えるため）。
                  boxes 以外は先にこれを
    turtlefns     A Few Sketching Tricks（p.36〜39）: dragon、hil、squig90、squiggle、draw、
                  rubberband、brush、cobweb など。先に added
    xyfns         rectangle（p.40、p.92〜）。先に added
    xydic         xydic（p.94〜）。先に added・xyfns
    xfer          xfer・copym（p.87〜88）
    window        sched と window による窓（p.102〜）。先に added
    loopless      Loopless Scheduling の窓（p.107〜）。window の代わりに。先に added
    paragraph     A Sample Text Editor（p.110〜）。先に added・loopless
    polygons      Class of Polygons（p.26）: poly と polygon。マニュアルで「box と同じ」と省かれた
                  部分は box から補った。先に boxes
    polygonmenu   Boxes as Menus（p.32〜35）: polygonmenu と、位置を受け取る polygon。先に boxes
    link          A Smalltalk Class Example（p.55）: link と hp
    payment       Figuring the Amortization of Loans（p.84〜86）: report、demand、float の $、
                  payment、stringof（p.87）。$ は Ctrl+4
    commander     Commander Turtle（p.96〜97）: colorframe と commander
    control       Control Classes（p.98〜100）: if、makelist、Boolean、while、event、until
    simpula       "Simpula"（p.117〜120）: EventNotice、SQS、blob。Simpula を作ってある。
                  Simpula schedule blob のあと repeat (Simpula activate) で動く（止めるのは ESC）
    hospital      A Simple Hospital Simulation（p.121〜）: マニュアル末尾の LivelyWeb 向けの版から、
                  department、patient、dept、routine135 など。先に simpula。rand を差し替えるので、
                  blob を動かすのはこれより前に
    spacewar      マニュアルにはないもの: Smalltalk-71 版の Spacewar（アラン・ケイ）を Smalltalk-72 に
                  移したもの。絵（船・炎・魚雷・爆発）も、作り（moveship・display・crash・explore など
                  の手続きと、宇宙船・魚雷のクラス）も元の版にならう。ほかは要らない

  setup は、どれも st72.dsk に入れてあります。手元で直したものは、たとえば次のように入れ直します:
    ruby st72text.rb toalto st72samples/window.txt window
    ruby altofs.rb st72.dsk put window

  例（RESUME SMALL.SV のあと。行の終わりは ↓）:
    filin 'boxes'
    ☞joe ← box
    joe grow 50
    joe turn 30
    joe is ?
    joe⒮size                ⒮ は Ctrl+S
    filin 'added'
    filin 'turtlefns'
    ☺ erase home up. dragon 8


■ vmem を元に戻す

  SMALLTALK は起動するとき、ディスクの vmem を最初の世界として読みます。ALLDEFS から組み立てるには、
  vmem が配布時の ovmem と同じでなければなりません。st72.dsk と shazam.dsk は setup が戻してあります。

  ・ほかの vmem（配布されたままの animation.dsk のものなど）では、そこに残っていた世界が起動します。
    その世界の filin では、画面が消えて ALLDEFS を読み込んでいるように見えますが、定義は入りません。
    junta の後に動くのはその古い世界です（ALLDEFS の版の行を書き換えても、表示は変わりません）。
    下のように filin を定義して読み込むと、"false←falseclass." の行で "symbol has no value." になります。
  ・配布時の ovmem の世界には filin がありません。先に "to filin x (:x. CODE 16)" と定義してから
    filin "ALLDEFS と打ちます。その前にほかのもの（"foo←3 など）を定義すると、組み立てが壊れ、
    Swat に落ちます（"Break at 0"。altorb・palo・Interim・ContrAlto のどれでも同じ）。

  ほかのディスクでは:

    確かめる:
      ruby altofs.rb DISK same vmem ovmem

    違っていたら、次のどれかで戻します。

    （a）altofs で:
      ruby altofs.rb DISK get ovmem ovmem.bin
      ruby altofs.rb DISK inplace ovmem.bin vmem

    （b）当時の OS で（先に patch_copy.rb で COPY を直しておく）:
      DELETE VMEM
      COPY VMEM ← OVMEM
      Y

    （c）Smalltalk の中で（junta の後。↓ で 1 行ずつ）:
      ☞o←file 'ovmem'. ☞v←file 'vmem'.
      for i to 72 (for j to 512 (v←o next)). v close. o close.


■ COPY を使う（patch_copy.rb）

  ディスク上の COPY.（1975-09-20）には、ファイルの読み書きの処理に不具合があり、ディレクトリの並びに
  よってはそれを読み違えて Swat に落ちます。次で直します（エミュレーターを閉じてから）:

    ruby patch_copy.rb st72.dsk

  使い方（Executive で）:
    COPY X.SM ← ALLDEFS
  終わると「Ready To Boot? Type Y:」と聞くので Y を打ちます。Alto が起動し直して Executive に戻ります。
  ← は PC の ← キーで打ちます。


■ SMALLTALK をビルドし直す

  setup が一度ビルドしています。.SR を書き換えて試すときなどは、st72.dsk の複製で行ってください。
  st72.dsk には setup が BUILD.CM を残してあります（BUILD.CM は最初に SMALLTALK や .BR を消します）。

    Windows:        copy st72.dsk build.dsk
    macOS / Linux:  cp st72.dsk build.dsk
    ruby altorb.rb build.dsk --cmd "@BUILD.CM"

  ASM でおよそ 50 本の .SR をアセンブルし、CONCAT と BLDR で SMALLTALK を作ります。
  CRuby で 5〜6 分（altospin なら 10 秒ほど）かかります。最後に BLDR が「43127 is the first unused word」と
  出せば完了です（「1 UNDEFINED EXTERNALS」も出ますが、元の実行ファイルと同じものができます）。
  .SR は altofs.rb で取り出し・書き戻しします。Executive では、@ とファイル名でコマンドファイルを実行します。
  正式な形（@BUILD.CM@）の閉じる @ は、行の終わりなら省けます。

  アニメーション版も、shazam.dsk の複製で同じようにビルドし直せます（ABUILD.CM。ASM するのは
  およそ 60 本で、CRuby で 8 分ほど）:
    ruby altorb.rb build.dsk --cmd "@ABUILD.CM"


■ 窓なしで動かす（autotype.rb・run_headless.rb）

  autotype.rb は、手順を打ち込み、処理が終わるのを待って次を打ち、最後にディスクを書きます。
  setup が使っているものです。CRuby でも、Spinel でコンパイルしても（spinel/autotype）動き、同じ手順
  なら同じディスクができます。

    ruby autotype.rb DISK OUT 手順...

    手順:
      文字@N     文字を打ち（\r ＝ RETURN、\n ＝ LF、_ ＝ ←）、最低 N フィールド進め、打ち終わって
                 表示が 300 フィールド続くまで待つ
      ?名前@N    ディスクにファイル「名前」が現れるまで進め、現れてから N フィールド待つ
                 （初めからあるファイルだとすぐに進むので、ないファイルを待つこと）
      @N         待つだけ
    OUT は上書きしません。起動と最初の 300 フィールドは、最初の手順の前に済みます。

    例（日付を入れて RESUME し、3+4 を打って保存）:
      ruby autotype.rb st72.dsk out.dsk '12/12 1200\r@300' 'RESUME SMALL.SV\r@1500' '3+4\n@300'

  run_headless.rb は、引数を順に処理する試験用の道具です。
    数字       その命令数だけ進める
    xxx.png    その時点の画面を PNG に保存する
    それ以外   打つ文字（\r ＝ RETURN、\n ＝ LF。_ は ←）
  ディスクへは書き戻しません。

  例（RESUME して 3+4 を doit）:
    ruby run_headless.rb st72.dsk 6000000 "12/08 1200\r" 6000000 "RESUME SMALL.SV\r" 15000000 "3+4\n" 5000000 st.png


■ アニメーション版 SMALLTALK と SHAZAM（RAMLOAD したマイクロコードで動くもの）

  アニメーション版は、RAMLOAD で NLRGCODE.MB（1022 語のマイクロコード）を制御 RAM に載せ、
  Alto を起動し直してから動かします。起動し直した後は、エミュレーターのマイクロコードが RAM のものに
  替わり、ROM にない命令（TRANS・GLUE・VSTORE・VORK・MMUL など）が使えるようになります。

  altorb は、そのときだけ「マイクロコードの段」で動きます（ucode.rb。Contralto2 の CPU を書き写したもの、
  ROM イメージは ROM/ フォルダ。「要るもの」を参照）。
    ・ふだんの Nova 命令は今までどおり速い Nova の段で動かす
    ・ROM にない命令に出会ったら、RAM のマイクロコードを本当に 1 マイクロ命令ずつ実行する
    ・よく使う TRANS・GLUE・VORK・VSTORE は、マイクロコードの実行と突き合わせて確かめた Ruby の処理で
      直接行う（hle_anim.rb、NLRGCODE のときだけ）。そのときも、マイクロコードならかかる拍数の分だけ
      装置の時間を進めるので、1 フィールドの間にできる仕事の量はマイクロコードで動かしたときと揃う
  Alto I の ROM（Contralto2 の SystemType = Alto I と同じ）の動き方に合わせてあります。


  shazam.dsk では:
    ・アニメーション版の実行ファイル SMALLTALK（と .BS・.BM）は、
      setup が当時のソースから ABUILD.CM でビルドしたもので、ADISP のソース（adisp.sr）は
      setup/adisp-fix.diff で直してあります（窓の境界の比較と、窓の上下の範囲を戻すところ）。
      直す前の adisp.sr でビルドすると、animation.dsk の SMALLTALK と 1 バイトも違わないものが
      できることを確かめてあります
    ・RAMLOAD のあとに SMALLTALK と打てば、アニメーション版が起動します
    ・asmall.sv は setup が作ったもので、SHAZAM が読み込んであります

  setup がしている手順を、手で打つなら（Executive で。RAMLOAD のあと Alto が自動で起動し直す）:

      @a@                                RAMLOAD/N NLRGCODE.MB/F 20/S 0/V と同じ（ディスクの a. に
                                         書いてある。RAMLOAD のあと Alto が起動し直す）
      SMALLTALK
    junta までは Enter で:
      to filin x (:x. CODE 16)
      filin "AALLDEFS                    流れ終わって止まるまで待つ
      junta
    ここから行の終わりは ↓ キー（LF）。1 行ずつ、前の行の処理が終わってから次を打つ
    （処理中に打ったキーは失われたり、前の行と混ざったりします）:
      mem 0161 ← mem 0155 ← mem 074.     この 2 行は必ず手で打つ（filin では動かない）
      expand 0
      filin 'shazam.sm'
      filin 'shazamfix.sm'
      filin 'shazamtweak.sm'             （拡張。使わないなら飛ばす）
      disp clear. file 'asmall.sv' save ? () init.
    ? は条件の記号（⇒ と表示されます）を打つためのキーです。save は保存のときは file を返すので ? () で
    その行を終え、再開したときは false を返すので init が走ります（RESUME ASMALL.SV で「SHAZAM at your
    service」と出ます）。init の後の世界は保存しても再開できないので、再開のたびに init を走らせます。
    ← は PC の ← キーです（PC の _ キーは ¯ という別の字になります）。

  すぐ試す（setup のあとで）:

    ruby altorb.rb shazam.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" --cmd "RESUME ASMALL.SV"

    init がひとりでに走ります（「SHAZAM at your service」）。マウスを下の文字の窓に置いて
    movie 5 ↓、名前（例: ball）↓ で、左に movie 窓が出ます。使い方は docs/shazam_ja.md（SHAZAM のマニュアル）を見てください。
    実機の速さで動きます（F11 で全速）。

  確かめたこと:
    ・ROM のマイクロコードと RAM のマイクロコード（NLRGCODE）それぞれで、Nova の段と命令ごとに突き合わせ、
      OS と Smalltalk の数百万命令でレジスタとメモリが一致した
    ・RAMLOAD → 再起動 → RESUME ASMALL.SV（init が走る）→ movie 5 → copy で cel 窓が開くところまで動いた
  速さ: アニメーションの命令を多く使う所では、ふだんより遅くなります（それでも実機と同じかそれ以上）。


■ 知っておくとよいこと

  ・アニメーションや操作の感じが当時のままになるよう、実機の速さで始めます。F11（または
    --full-speed）で全速になり、このコンピューターで出せるだけの速さで動きます。実機（毎秒 60
    フィールド）の何倍になるかは CPU によります。目安として、RESUME SMALL.SV の直後の SMALLTALK-72 を
    spinel/bench（CRuby では bench.rb）で窓なしで動かしたときは:
      Intel Xeon 2.1 GHz の 1 コア（ほかと共用のクラウドの計算機なので、測るたびに 1〜2 割ぶれる。
      Ruby 3.3。7-Zip のベンチマーク `7z b -mmt1` の総合評価で約 3,900 MIPS）:
        altorb（CRuby）       毎秒約 400 フィールド、実機の約 7 倍
                              （SHAZAM の movie 窓が出ている所ではこれより遅い）
        altospin（Spinel 版） 毎秒約 14,000 フィールド、実機の約 230 倍
      小型ノート PC の第 11 世代 Core i7（i7-1195G7。同じ 7-Zip のベンチマークで約 3,800 MIPS）:
        altospin（Spinel 版） 毎秒約 12,800 フィールド。窓を出した全速では約 11,900
    両者の比（altospin は CRuby の約 35 倍）は、計算機が変わってもあまり変わりません。
    このファイルにある所要時間は、どれも上のクラウドの計算機で測ったものです。自分の PC で
    `7z b -mmt1` を実行して総合評価（Tot の行の 3 番目の数）を比べれば、おおよその速さの比が分かります
    （ただし、同じ評価の CPU でも、エミュレーターの速さは 2 割ほど違うことがあります）。
    手元の速さは、altospin を --stats を付けて起動すると、閉じたときに毎秒のフィールド数を表示します。
    Alto の時計（mem 280）で時間を測るプログラムは実時間の経過を見るので、この速さに左右されません。
  ・キーを押す・離す（手で打ったもの・貼り付け・--cmd）は待ち行列を通し、1 つずつ、2 フィールド以上
    間を空けて Alto に届けます。押したキーは少なくとも 2 フィールド押されて見えます。
    SMALLTALK-72 のキーボードの処理（GCHAR）は、割り込みから 1 秒に 60 回呼ばれ、1 回に
    変化を 1 つ（走査の順で最初のもの）しか拾いません。変化が 2 つたまっていると走査の順で受け取られる
    ので、ball が abll に、貼り付けた "（Shift+'）が ' になってしまいます（' のキーは Shift より先に
    走査される）。
    そこで、メモリに GCHAR があるときは、GCHAR が前の変化を受け取ってから（GCHAR の覚えている状態が
    キーボードと同じになってから）次を出します。2 秒待っても受け取らなければ（SMALLTALK が忙しい、または
    もう動いていない）、また受け取るようになるまで時間だけで進めます。
    割り込みは拾った字を 64 語の待ち行列に入れ、SMALLTALK は文字が欲しいときにそこから読みます。
    評価や filin で忙しい間は待ち行列がたまる一方で、63 字たまると、その先の字は捨てられます。長いものを
    貼り付けると、ところどころ字が抜けるのはこのためです。そこで、48 字以上たまっている間は、キーを押す
    変化を出しません（ESC は割り込みが待ち行列より先に調べるので、止めません）。10 分たっても空かなければ、
    もう読まないものとみなして出します。
  ・全速のときは、キーを押していなくても CPU を使い続けます。実機の速さに抑えると、余った時間は休みます。
  ・ふだんは ROM やマイクロコードを動かさず、Nova 命令の段で動きます。RAMLOAD したマイクロコードへ行く命令と、
    Alto II XM での BITBLT と Alto II の ROM が RAM へ振り分ける命令だけを、マイクロコードの段で動かします。


■ Alto II XM と Smalltalk-76

  altorb は起動する前に、そのディスクから起動する OS の版（Executive が「OS Version 20/16」と出す数）を
  読み、OS 12 より新しいとき、またはディスクが Diablo 44（.dsk44）のときは、自動で Alto II XM（拡張
  メモリ付きの Alto II）として動きます。SMALLTALK-72 のディスク（animation.dsk など）の 1975年の OS には
  版の番号がなく、これと OS 12 以前は Alto I として動きます（SMALLTALK-72 の RAMLOAD するマイクロコードは
  Alto I 用）。--xm と --alto1 で、この判断を変えられます。（OS 18/16 や 20/16 のディスクは Alto II が
  必要です。Executive が BITBLT を使うため。）
    ・メモリは 64K 語 × 4 バンク。177740〜177757 がタスクごとのバンクのレジスタ
    ・VERS は 30003（Alto II XM）。XMLDA・XMSTA（別のバンクの読み書き）
    ・BITBLT と、RAM のマイクロコードへ行く命令は、Alto II の ROM（ROM/AltoII）のマイクロコードを
      そのまま実行する（Alto II のメモリの拍、XMAR、2K ROM の SWMODE を含む）
    ・表示のビットマップは表示タスクのバンクから読む（Smalltalk-76 はバンク 1 に置く）

  Smalltalk-76（setup が作る xmsmall.dsk44 の xmsmall.boot）を動かす例:

    ruby altorb.rb xmsmall.dsk44 --cmd "resume xmsmall.boot"

  起動して Executive が出たら、自動で resume xmsmall.boot を打ちます（手で打っても同じ。
  bootfrom xmsmall.boot でも動きます）。setup が整えた画面（右に作業領域、中央にブラウザー、左上に
  対話の窓）から始まります。元の xmsmall.dsk（Diablo 31）でも動きますが、新しいファイルを置く余地が
  ほとんどなく、画面も整えていません。
  Smalltalk の窓が出たら、マウスで窓を選んで使えます。
  ただし CRuby では毎秒 20〜30 フィールドほど（実機の半分以下）しか出ないので、Spinel 版（spinel/）が
  おすすめです（全速なら窓ありで毎秒 700〜950 フィールドほど。F11 か --full-speed）。

  使い方のこつ（「How To Use the Smalltalk-76 System」1979 より。こちらで確かめたもの）:
    ・左上の対話の窓（Welcome to Smalltalk …）: マウスを入れてボタンを押し、式を打って ↓（LF ＝ doit）。
      例: 3 + 4 ↓ → 7、30 factorial ↓ → 265252859812191058636308480000000
    ・コードの窓（右の UserView workspace など）: 式を打って ESC（いま打った文を選ぶ）→ 右ボタン（黄）の
      メニューで doit。値は式のすぐ後ろに入る。赤（左）ボタンでなぞって選んでもよい
    ・終わるとき: 対話の窓で user quit ↓。いまの環境を xmsmall.boot に書いて Executive に戻る。
      次は resume xmsmall.boot（または bootfrom xmsmall.boot）で、やめたところから
    ・マウス: 左＝赤（選ぶ）、右＝黄（編集のメニュー）、中＝青（窓のメニュー。Alt/Cmd＋右クリックでも）

  注意:
    ・左上の対話の窓は文字を編集できません。マウスは窓を起こすのに使うだけです
    ・式の終わりにピリオドを付けると、効果だけを評価し、値は入りません
    ・Smalltalk-76 の状態は F12 で保存できます（alto.snap と alto.state。.state は Spinel 版でも読める）。
    ・Smalltalk-76 がイメージ（xmsmall.boot）を書くのは、quit したとき（user quit か、背景の
      メニューの quit）だけです。quit せずに窓を閉じると、イメージは最後に quit したときのまま
      です。setup が整えた画面からやり直すには、xmsmall.dsk44 を消して ruby setup/setup.rb st76
      を実行します（xmsmall.dsk44.bak があれば、それを戻しても同じ）。
    ・Ethernet・Trident・音などはありません。
    ・バンク: エミュレーター（タスク 0）は自分のふだんのバンクで動き、ディスクはセクタ・タスク（4）と
      語タスク（14）、表示は語タスク（9）のバンクを使います。DCB の連鎖・カーソルなど決まった番地はバンク 0。



■ 3K の制御 RAM と Smalltalk-80

  Alto 用の Smalltalk-80 は、3K 語ほどある専用のマイクロコードで動きます。これには、制御 RAM を 3 バンク
  持つ 3K RAM のオプションを付けた Alto II が要ります。altorb は、そのマイクロコードを載せるプログラム
  fillRam.run がディスクにあれば、Alto II XM にこのオプションを持たせます（--3k を付ければどのディスクでも）:
    ・制御 RAM は 1K 語のバンクが 3 つ。RDRAM と WRTRAM は、番地の 010000 と 020000 の桁でバンクを選ぶ
    ・SWMODE はその機械と同じように ROM0 と RAM0〜2 を切り替える（ContrAlto の 3K RAM の機械と同じ選び方）。
      S レジスタは 8 バンクで、ESRB<- で選ぶ
    ・JMPRAM は ROM のマイクロコードを通して実行するので、どのバンクに跳ぶかは実機と同じに決まる
    ・Smalltalk-80 はマイクロコードから Nova 命令にめったに戻らないので、マイクロコードは 20 万拍ずつに
      区切って走らせ、その合間に窓の更新と入力を扱う。区切りの途中の状態も .state に保存される
  ディスクは、GitHub にある Humberto Naves 氏の alto_files の asprstlk.dsk（1981 年 2 月版。disks/other/fixed
  にあり、保存されていたディスクの傷を同氏が直したもの）です。動くディスクは Diego Gomez Deck 氏に
  教えてもらいました。setup は、その写しを Diablo 44 にして st80.dsk44 を作ります（イメージを保存する
  空きのため）。

    spinel/altospin st80.dsk44 --cmd @load.cm@

  ディスクの load.cm の中身は fillram;d80Load alto.im です。fillRam は 3 バンクが書けると「Good Ram Load」と
  答え、d80Load がイメージ alto.im を読み込んで動かします。「'Hi Folks!'」とブラウザーが出ます。
  altospin は全速で毎秒 270〜360 フィールドほど（実機は 60）で動きます。CRuby は実機の 12 分の 1 ほどで、
  起動するだけで 10 分ほどかかります。使い方は docs/st80_ja.md にあります。
  保存は snapshot（背景のメニューか、user snapshot を doit）で、--cmd @snap.cm@ でそこから再開できます。
  終わるときは窓を閉じてください。quit は、最後に呼ぶプリミティブ（InLd:）が d80Load にないので
  Swat を呼びます。
  Smalltalk-80 は画面の上の 80 本を空けて表示し、カーソルをマウスの位置より 80 本下に置きます（実機の
  マウスは相対的に動くので問題になりません）。altorb は、Alto のカーソルが窓のポインターの下に来るように
  マウスの位置を決めます。カーソルとマウスの位置の差が 3 回続けて同じなら、それを引きます。


■ altospin（Spinel でコンパイルした版。ネイティブで速い）

  spinel/ に、Matz の AOT コンパイラ Spinel でコンパイルする版（altospin）があります。
  同じ alto.rb などをそのまま C に変えて、Linux（WSL の Ubuntu を含む）のネイティブのプログラムにします。
  働きは altorb.rb と同じで、全速なら CRuby の約 30 倍速く動きます。窓なしの autotype も一緒に
  コンパイルされ、setup はそれがあれば使います。作り方と、確かめた Spinel の版は spinel/readme.txt。
  コンパイルしたプログラムは同梱していません（OS・CPU・ライブラリの版に左右されるため）。
  状態は .state でやりとりします（.snap は CRuby 専用。spinel/dumpcore.rb で .state に変えられる）。


■ st72rb（おまけ）

  st72rb/ は、Smalltalk-72 の評価器と表示の機械語を Ruby に書き写したもので、Alto のエミュレーターを
  使わずに動きます。起動は 1 秒ほどで、手元のフォルダのファイルをそのまま読み書きできます。
  使うデータ（VMEM・ALLDEFS・st8.al）は animation.dsk から setup が書き出します。
  使い方は st72rb/readme_ja.txt。


■ 謝辞と権利について

  altorb は BSD 3-Clause License で公開しています（LICENSE）。

  マイクロコードの段（ucode.rb・urom.rb・udis.rb）は、Josh Dersch 氏の Contralto2
  （https://github.com/jdersch/Contralto2。Copyright (c) 2016-2020 Living Computers: Museum+Labs、
  Copyright (c) 2016-2024 Josh Dersch）の一部を Ruby に書き写したもので、その BSD 3-Clause License に
  従って使っています。Contralto2 は ContrAlto の後継で、altorb は最初 ContrAlto をもとに書きましたが、
  書き写した部分の働きはどちらも同じです。正確で完全な Alto のエミュレーターが必要なときは
  Contralto2 をお使いください。

  ROM イメージ、ディスクイメージとその中のソフトウェアは Xerox のもので、このパッケージには入って
  いません。fetch.rb（setup/setup.rb）は、ROM とディスクのイメージを配布している Contralto2 から
  取ってきます。asprstlk.dsk（Smalltalk-80）は、Humberto Naves 氏の alto_files
  （https://github.com/hsnaves/alto_files。コンピューター歴史博物館と Bitsavers が公開しているファイルを
  集め、一部は同氏が直したもの）から取ってきます。動く Smalltalk-80 のディスクは Diego Gomez Deck 氏に
  教えてもらいました。setup/BUILD.CM と setup/ABUILD.CM は、animation.dsk にあるソースから非アニメーション版と
  アニメーション版の SMALLTALK をビルドするための命令の一覧（ASM・CONCAT・BLDR）です。animation.dsk には
  入っていません。
  setup/adisp-fix.diff は adisp.sr への修正の差分だけを持ち、setup が animation.dsk の adisp.sr に当てます。
  AALLDEFS も同梱せず、setup が animation.dsk の ALLDEFS から節を除いて作ります（setup/patches.rb）。

  st72samples/ のプログラムは、Smalltalk-72 Instruction Manual（Xerox PARC、1976 年 3 月）に載っている
  ものを写し、1975 年版で動くように補ったものです（補った部分は added にまとめてあります）。

  SDL2.dll は SDL（Simple DirectMedia Layer、https://www.libsdl.org/）の Windows 用の配布物
  （SDL2-2.32.10-win32-x64.zip、https://github.com/libsdl-org/SDL/releases）からそのまま取ったもので、
  zlib ライセンスに従って同梱しています（README-SDL2.txt）。SHA-256:
  b37740a72a7a9706216df9f0134894bb7a850b356fd149398c67d874cbcfacb4
