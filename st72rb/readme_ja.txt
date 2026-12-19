Smalltalk-72 Ruby 版（st72rb）
================================

（英語版: readme.txt）

■ これは何か

  1975年5月版の Smalltalk-72（Xerox Alto の SMALLTALK）を、Ruby だけで動かすものです。
  評価器と表示（dispframe）の機械語を Ruby に書き写してあり、Alto のエミュレーターは使いません。
  起動すると、種の VMEM に ALLDEFS を読み込んで junta まで済ませ、「Welcome to SMALLTALK [May 5]」の
  窓が出ます。起動は 1 秒ほどです。

  本物の SMALLTALK や当時の OS をそのまま動かしたいとき（ビルドや、OS の道具を使うとき、
  当時のディスクの中身を使うとき）は、一つ上のフォルダの altorb（Nova 命令の段で動く Alto のエミュレーター）を
  使ってください。

  st72rb にあって altorb にないもの:
    ・写し取り（Alt+C / Alt+X）。画面に出た文字をクリップボードへ写す
    ・ホストのフォルダを直接読み書きする（.sm を手元のエディタで開ける。UTF-8 の読みやすい版も出す）
    ・すぐに起動する。窓なしで試験するのが簡単


■ 要るもの

  ・Ruby 3.0 以降（gem は要りません。標準の Fiddle で SDL2 を呼びます）
  ・SDL2 のライブラリ（窓を出すときだけ）
      Windows : altorb に同梱の SDL2.dll（一つ上のフォルダ）をそのまま使います。64 ビットの Ruby で動かしてください
      macOS   : brew install sdl2
      Linux   : sudo apt install libsdl2-2.0-0


■ 入っているもの

  run_st72.rb     起動する本体
  st72_vm.rb      評価器（EVAL と CODE の書き写し）
  st72_io.rb      ファイル・キーボード・save/load・貼り付け・写し取りなど
  st72_disp.rb    dispframe（DSPCH.SR などの書き写し）
  st72_reader.rb  読み取り（read）
  st72_hash.rb    アトムの表
  vmem_decode2.rb 種の VMEM を読み解く
  alto_display.rb Alto の画面（ビットマップ）
  alto_text.rb    Alto の文字と UTF-8 の読みやすい記号の相互変換
  sdl_view.rb     SDL2 の窓・キー・マウス
  HELLO.SM        試し用の小さなソース（中身は ☞zz ← 6*7.）

  次の 3 つは animation.dsk（Xerox のディスク。Contralto2 が配布）の中のもので、同梱していません。
  altorb のフォルダ（一つ上）で ruby setup/setup.rb を実行すると、ここへ書き出します
  （st72rb のためだけなら ruby setup/setup.rb st72rb。ディスクは作りません）。
  VMEM            種の VMEM（animation.dsk の OVMEM と同じもの）
  ALLDEFS         当時の定義ファイル（animation.dsk のもの）
  st8.al          フォント（animation.dsk の ST8.AL）


■ すぐ試す

  このフォルダで:

    ruby run_st72.rb VMEM ALLDEFS st8.al

  窓を 2 倍の大きさで開く:

    Windows（コマンドプロンプト）:
      set SCALE=2
      ruby run_st72.rb VMEM ALLDEFS st8.al

    Windows（PowerShell）:
      $env:SCALE=2; ruby run_st72.rb VMEM ALLDEFS st8.al

    macOS / Linux:
      SCALE=2 ruby run_st72.rb VMEM ALLDEFS st8.al

  窓の大きさは、あとからマウスで変えることもできます。

  窓は既定で CPU だけで描きます（GPU のレンダラーは環境によって失敗するため）。GPU のレンダラーで
  描くときは GPU=1 を付けます（例: GPU=1 ruby run_st72.rb VMEM ALLDEFS st8.al）。
  前に出した画面と同じなら描き直しません。


■ 窓の中で試すこと

  行の終わりで ↓ キー（Alto の LF ＝ doit）を押すと評価されます。Enter は改行です。
  ← は PC の ← キー、☞ は " キー（Shift+'）で打ちます。

    3+4                         → 7
    ☞x←3+4.                     （打つキー: " x ← 3 + 4 .）
    x*2                         → 14
    filin 'HELLO.SM'            HELLO.SM を読み込む
    zz                          → 42
    filout 'OUT.SM' ☞(zz)       zz の定義を OUT.SM に書き出す（☞ は " キー）
    file 'WORLD.SV' save        世界まるごとを WORLD.SV に保存する
    file 'WORLD.SV' load        保存した時点に戻る（戻った先の save が false を返す）

  試した結果の例（窓なしで実行して確かめたもの）:
    filin 'HELLO.SM' → zz+1 で 43
    save したあと ☞zz←1. として load し、zz で 42 に戻る


■ キーとマウス

  PC のキーは Alto のキーの位置に写します。
    ←               Alto の矢印キー（←）。Shift+← で ↑
    ↓               LF（doit）
    Enter           RETURN（改行）
    F1 / F2 / F3    右端の空きキー（上・中・下）
    F4              LOCK
    F5〜F9          5 鍵のキーセット（F5 が左端、F9 が右端。ContrAlto と同じ）
                    Smalltalk からは mem 0177030 で読める（押したキーのビットが 0 になる）
    ESC             割り込み。走っているものを止めて最上位に戻る（Ctrl+Shift+ESC でも同じ）
    Alt+V           クリップボードの文を、キーを打つ形で送り込む
                    （Mac は Cmd+V。Shift+Insert でも可。UTF-8 の記号は Alto の文字に戻す）
    Alt+C           写し取りを始める。以後、画面に出た文字をクリップボードへ写し続ける
                    （窓のタイトルに「capturing text」と出る）
    Alt+X           写し取りを終える
  マウス: 左＝赤（上のボタン）、中＝黄、右＝青（下のボタン）

  注意: PC の _（Shift+-）は ← ではなく ¯ になります（当時のキーボードどおり）。


■ ファイル

  ・st8.al のあるフォルダが、Smalltalk から見えるフォルダ（dp0）です。
  ・Smalltalk のソースの拡張子は .sm です（当時の流儀）。
  ・Smalltalk がテキストを書き出すと、utf8 というフォルダに、記号を UTF-8 に直した読みやすい版も
    同時に書きます。環境変数 ST72_UTF8 で変えられます:
      mirror   （既定）元の Alto 形式と、utf8/ に読みやすい版の両方を書く
      replace  読みやすい UTF-8 版だけを書く
      off      変換しない
  ・UTF-8 で書かれたテキスト（記号入り、または改行が LF だけのもの）は、読むときに Alto の文字へ
    直します（off のときを除く）。手元のエディタで書いた .sm をそのまま filin できます。
  ・Alto の文字と UTF-8 の変換だけをしたいとき:
      ruby alto_text.rb ALLDEFS                        → ALLDEFS.disp.txt（読みやすい版）
      ruby alto_text.rb --to-alto MY.txt MY.SM         → Alto 形式の MY.SM
  ・save で作るファイルは Ruby 版だけのもので、本物の SMALLTALK とは互換がありません。


■ 窓なしで動かす（試験・自動実行）

  書式:
    ruby run_st72.rb VMEM ALLDEFS st8.al --headless "打つ文字" 画面.png

  打つ文字は GCHAR のコード（窓の中で打つのと同じ文字）です。
    \n  LF（doit）
    _   ←
    "   ☞
    \v  環境変数 PASTE で指定したファイルの中身を、貼り付けとして打ち込む
  打ち終わって入力待ちになると止まり、画面を PNG に保存します。

  例（macOS / Linux / Git Bash。PowerShell でも ' で囲めばほぼ同じ）:

    # 3+4 を評価して画面を保存
    ruby run_st72.rb VMEM ALLDEFS st8.al --headless '3+4\n' out.png

    # 代入して使う
    ruby run_st72.rb VMEM ALLDEFS st8.al --headless '"x_3+4.\nx*2\n' out.png

    # HELLO.SM を貼り付けとして打ち込み、画面に出た文字を端末にも表示する
    PASTE=HELLO.SM CAPTURE=1 ruby run_st72.rb VMEM ALLDEFS st8.al --headless '\v\nzz+1\n' out.png

  PowerShell で環境変数を付けるとき:
    $env:PASTE="HELLO.SM"; $env:CAPTURE=1; ruby run_st72.rb VMEM ALLDEFS st8.al --headless '\v\nzz+1\n' out.png

  試験用の環境変数:
    CAPTURE=1     最後に、写し取った画面の文字を表示する
    PASTE=FILE    打つ文字の中の \v の位置で、FILE の中身を貼り付ける
    LIMIT=N       N 歩で止める
    ESCAT=N       N 歩目で ESC を押したことにする
    SHOWFILES=1   最後に、開いたファイルの一覧を表示する
    KEYS="..."    （窓ありのとき）起動直後に打つ文字


■ まだないもの

  ・CODE 50 の 20〜23（サブディレクトリ）、CODE 30・32・33・34・43
  ・leech で、過去のオブジェクトの値を見ること
  ・タートルで文字を書く機能（元の SMALLTALK にもありません）
