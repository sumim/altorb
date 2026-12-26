altospin — Spinel（Matz の AOT 版 Ruby）でコンパイルした altorb
=================================================================

（英語版: readme.txt）

altorb の Ruby のソース（alto.rb・ucode.rb・hle_anim.rb など）を、Spinel で C に変えて
ネイティブのプログラム altospin にします。働きは altorb.rb と同じで、全速なら CRuby の約 30 倍、
窓を出したままでも毎秒 1 万フィールドほど出ます（実機は毎秒 60 フィールド）。
Linux と macOS 向けです。Windows では WSL（WSLg で窓が出る WSL2。Windows 11 と新しめの Windows 10）で動かします。

  altospin.rb   本体（引数の処理、キーとマウス、打鍵、貼り付け、速さの調整）
  sdl_spin.rb   SDL2 を呼ぶ小さな C の層（画面の描画も C）。SDL の開発用ヘッダは要らない
  build.sh      altospin・bench・autotype（../autotype.rb）をコンパイルする
  dumpcore.rb   CRuby で .snap を .state に変える（Spinel 版は .snap を読めないため）
  bench.rb      窓なしで心臓部だけを走らせて速さを測る（CRuby でも Spinel でも同じ結果になる）
  setupspin.rb  setup を CRuby なしの一つの Spinel のプログラムにしたもの（Android 版が使う。使い方はファイルの頭）。
                build.sh ではコンパイルしない: spinel setupspin.rb -o setupspin

autotype は、手順を窓なしで打ち込むもの（../autotype.rb。CRuby でもそのまま動く）を、同じように
コンパイルしたものです。../setup/setup.rb は、これがあれば使い、準備が 30 秒ほどで終わります。

altorb 本体の .rb には、Spinel 向けに型の注釈（# @rbs ... の行）を足してあります。
CRuby にとってはただのコメントなので、altorb.rb の動作は変わりません。

確かめた Spinel の版（Spinel はまだ変わり続けているので、うまくいかないときはこの版で）:
  9fb53c5d（altospin を作ったときの版） altospin・bench・autotype
  0ffbd837f4（2026-12-13）     altospin・bench・autotype。結果は 9fb53c5d 版・CRuby と 1 バイトも違わない
  3739525c9f（2026-12-19）     altospin・bench・autotype。setup が作るディスクは 1 バイトも違わない。
                               setupspin も setup.rb と同じディスクを作る
  版を指定して取るには: git clone https://github.com/matz/spinel.git && cd spinel && git checkout 3739525c9f
  確かめた環境は Linux（x86-64）です。
コンパイルしたプログラムは同梱していません（OS・CPU・ライブラリの版に左右されるため）。


■ 1. 用意（WSL の Ubuntu の例）

  sudo apt install build-essential git curl unzip ruby libsdl2-2.0-0

  Spinel を作ります（altorb と同じ階層に置くと build.sh がそのまま見つけます）。

  git clone https://github.com/matz/spinel.git
  cd spinel
  make deps        # rubygems.org から prism と rbs の C ソースを取ってくる
  make
  cd ..

  make の途中で、おまけの sqlite3 パッケージが「undefined reference to sqlite3_db_name」などで止まるときは
  （システムの SQLite が 3.39 より古い。Ubuntu 22.04 など）、そのパッケージを外して作ります。
  altorb は使いません:

  make SQLITE3_AVAILABLE=no

  ※ make deps が取りに行けないときは、GitHub から同じ版を取って vendor/ に置けば作れます。
     版は Makefile の PRISM_VERSION / RBS_VERSION（試したときは 1.9.0 / 4.0.1）。

     git clone --depth 1 -b v1.9.0 https://github.com/ruby/prism.git prism-src
     (cd prism-src && ruby templates/template.rb)          # 生成されるヘッダを作る
     git clone --depth 1 -b v4.0.1 https://github.com/ruby/rbs.git rbs-src
     mkdir -p spinel/vendor/prism spinel/vendor/rbs
     cp -r prism-src/include prism-src/src spinel/vendor/prism/
     cp -r rbs-src/include rbs-src/src spinel/vendor/rbs/
     (cd spinel && make)

  フォルダの並びの例:
    ~/alto/spinel/          Spinel
    ~/alto/altorb/        この zip の中身（ディスクイメージもここへ）
    ~/alto/altorb/spinel/ ここ


■ 2. コンパイル

  cd ~/alto/altorb
  sh spinel/build.sh                        # 1 分ほど。UDis の警告が出ることがあるが無視してよい
  SPINEL=~/somewhere/spinel/spinel sh spinel/build.sh   # Spinel を別の場所に置いたとき

  ROM やディスクイメージはコンパイルには要りません（ROM は動かすときに読む）。fetch や setup の前に
  コンパイルしてかまいません。コンパイルしたら、altorb のフォルダで ruby setup/setup.rb を実行すると、
  spinel/autotype を使って準備します（../readme_ja.txt の「始め方」）。


■ 3. 状態（.state）

  altospin の F12 は、その時点を alto.state（数を並べたテキスト）と alto.state.dsk（その時点のディスク）に
  保存します。CRuby の altorb.rb も --state で .state を読め、F12 では alto.snap と alto.state の両方を
  書きます。つまり、どちらの版で保存した状態も、もう一方で続きから動かせます。
  CRuby の .snap（Marshal 形式）は Spinel 版では読めないので、.snap しかないときは CRuby で変えます:

  ruby dumpcore.rb ../alto.snap alto.state


■ 4. 動かす（コピペで試せる例）

  altorb のフォルダで（st72.dsk・xmsmall.dsk44 は ruby setup/setup.rb が作る）:

  spinel/altospin st72.dsk --cmd "RESUME SMALL.SV"          Smalltalk-72（日付を打って RESUME）
  spinel/altospin st72.dsk --cmd "RESUME SMALL.SV" --scale 2   2 倍の窓で
  spinel/altospin st72.dsk --cmd "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V" --cmd "RESUME ASMALL.SV"
                                                            SHAZAM を当時の速さで（init ↓。F11 で全速）
  spinel/altospin xmsmall.dsk44 --cmd "resume xmsmall.boot"  Smalltalk-76（Alto II XM。ディスクの OS から自動）
  spinel/altospin --state alto.state                        F12 で保存したところから
  spinel/altospin st72.dsk --cmd "RESUME SMALL.SV" --stats  閉じるときに毎秒のフィールド数を出す

  引数（altorb.rb と同じ。--snap の代わりに --state）:
    DISK                  ディスクイメージ（既定 st72.dsk）
    --state FILE          状態ファイル（.state）から始める
    --cmd "命令"          起動したあと Executive に打つ命令。何度でも書ける（打ち終わるまでキーと
                          マウスは受け付けない）
    --date "mm/dd hhmm"   起動時に打つ日付（既定は今の時刻。日付を聞く 1975 年の OS にだけ打つ）
    --buttons alto        マウスのボタンを Alto の並び（左＝赤、中＝黄、右＝青）にする
    --scale N             窓の倍率（既定 1）。窓の大きさは後から変えられ、最大化・全画面にも
                          できる。画面は縦横比を保った整数倍（1 倍・2 倍…）で窓の中央に描き、
                          余りは黒
    --no-save             終わるとき、ディスクへ書き戻さない
    --full-speed          全速で始める（既定は実機の速さ、毎秒 60 フィールド。F11 で切り替え）
    --xm                  Alto II XM として動かす（新しい OS なら自動。../readme_ja.txt の
                          「Alto II XM と Smalltalk-76」）
    --alto1               ディスクからは Alto II XM と判断されるときでも、Alto I として動かす
    --stats               終わるとき、毎秒のフィールド数（と使ったレンダラー）を出す
    --gpu                 GPU のレンダラーで描く（既定は CPU だけ）
    --frames N / --ppm FILE / --testkeys "…" / --testpaste "…"   試験用（altospin.rb の頭に説明）
    -h                    使い方を表示する

  キーとマウスは altorb.rb と同じです（../readme.txt の「キーとマウス」）。
    F12 は alto.state と alto.state.dsk に保存します（./altospin --state alto.state で続きから）。
  終わり: 窓を閉じる。ディスクに書き込みがあれば DISK へ書き戻す（初回だけ DISK.bak に元を残し、
  小窓で知らせる）。--no-save のときは、書き戻すかを小窓で尋ねる。
          --state だけで始めたときは「state の名前.dsk」に書き出す（alto.state なら alto.dsk）。


■ 5. 速さを測る（窓なし）

  状態ファイルを 1 つ用意します。たとえば SHAZAM で movie 窓を出して映画を流しているところで F12 を押し、
  できた alto.state と alto.state.dsk を anim.state と anim.state.dsk に名前を変えます。

  ./bench anim.state 30000000              Spinel（spinel/ の中で）
  ruby bench.rb anim.state 3000000         CRuby（遅いので命令数を減らす）
  ./bench anim.state 20000000 nohle        HLE を使わず、マイクロコードをすべてマイクロ命令の段で実行

  同じ命令数なら、Spinel と CRuby で steps と sum の行が完全に一致します。

  測った値（Intel Xeon 2.1 GHz のクラウドの計算機の Linux。7-Zip のベンチマーク `7z b -mmt1` で
  約 3,900 MIPS。窓なし）:

                                         CRuby 3.3      Spinel       比
    SHAZAM の映画（HLE あり）              501 /秒    14,900 /秒    約 30 倍
    SMALLTALK（ready、Nova の段だけ）      447 /秒    19,100 /秒    約 43 倍
    SHAZAM の映画（nohle、マイクロコード）   50 /秒       740 /秒    約 15 倍
       マイクロ命令の段そのものは毎秒約 2,300 万拍（Alto の実機は毎秒約 588 万拍）
    （それぞれの部分を作ったときに測った値。ほかと共用の計算機なので測るたびに 1〜2 割ぶれます。
    readme のために測り直したときは、SMALLTALK で毎秒約 400 と約 14,000 でした。i7-1195G7 の小型
    ノート PC（同じ 7-Zip のベンチマークで約 3,800 MIPS）では、Spinel の SMALLTALK が毎秒約 12,800 でした）

    Smalltalk-76（Alto II XM）: 窓なしで CRuby 毎秒約 30 フィールド、Spinel 毎秒約 1,300 フィールド
                               窓ありの Spinel で毎秒約 700〜950 フィールド（実機の 12〜16 倍）
    ディスクから起動して「Welcome to Smalltalk」まで、Spinel の全速で約 30 秒
    （マイクロ命令を 1 つの Integer に詰めて Spinel の型が決まるようにし、Smalltalk-76 で約 2.4 倍になった）


■ 注意

  ・altospin は SDL2 の共有ライブラリ（libSDL2-2.0.so.0）とリンクします。コンパイルにも実行にも
    libsdl2-2.0-0 が要ります（開発用の libsdl2-dev は要りません）。
  ・ROM（../ROM。ruby ../fetch.rb で取ってくる。../readme_ja.txt の「要るもの」）は、コンパイルした
    フォルダの場所で探します。フォルダを動かしたときは、altorb の中で実行するか、環境変数 ALTORB_ROM で
    ROM のフォルダを教えてください（または コンパイルし直す）。
  ・WSLg では、窓の上にホストのマウスカーソルが出たままになります（WSLg が隠す指示を無視するため）。
  ・WSL では、ディスクイメージを Windows 側（/mnt/c/...）に置くと読み書きが遅くなります。
    WSL の中（~/alto など）に置くのがおすすめです。
  ・ESC は Alto の ESC キーとしてそのまま渡します。写し取り（Smalltalk-72 と SHAZAM の Alt+C / Alt+X、Smalltalk-76 の Alt+C）は altorb と同じく使えます。
  ・Spinel で見つけた不具合: 型の決まった Integer の配列を局所変数で持ち、そこへ型の決まらない（箱入りの）値を
    入れると、コピーに書かれて元に届かないことがある（alto.rb のディスクの処理で起きた。.to_i を付けて
    避けている。Spinel 9fb53c5d で確認）。変更のあとは、Spinel 版と CRuby 版の結果を bench で突き合わせると
    見つけられる。
