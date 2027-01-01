# alto.rb — Alto を Nova 命令の段で動かす（マイクロコードは書き写さず、その効果を Ruby で）
#   命令の意味は Contralto2 付属の altocode24.mu（Alto の Nova エミュレータのマイクロコード）に合わせる。
#   装置: ディスク（KBLK の DCB 連鎖、ContrAlto の .dsk）、表示（DASTART の DCB 連鎖）、カーソル、
#         マウス、キーボード、実時間時計、間隔タイマ、割り込み。
#   メモリの決まった番地（8 進）:
#     420 DASTART  421 V.INT  422 ITQUAN  423 ITBITS  424/425 マウス x,y  426/427 カーソル x,y
#     430 RTC  431-450 カーソルの絵  452 WW  453 ACTIVE  460-477 CONVERT の MASKTAB
#     500 PCLOC  501-517 割り込みの行き先  521 KBLK  522 KSTAT  523 KADDR  524 セクタ割り込み
#     525 ITTIM  527 TRAPPC  530- TRAP の行き先
#     177030 UTILIN（マウスのボタンとキーセット、押すと 0）  177034-177037 キーボード（押すと 0）
require_relative "ucode"
require_relative "hle_anim"
class Alto
  M = 0xFFFF
  PCLOC = 0o500; WWLOC = 0o452; KBLK = 0o521; DASTART = 0o420; RTC = 0o430
  MOUSELOC = 0o424; CURLOC = 0o426; CURMAP = 0o431; ITQUAN = 0o422; ITTIM = 0o525
  TRAPPC = 0o527; MASKTAB = 0o460

  class Unimpl < StandardError; end

  # @rbs @mem: Array[Integer]
  # @rbs @ac: Array[Integer]
  # @rbs @keys: Array[Integer]
  # @rbs @cram: Array[Integer]
  # @rbs @ram_starts: Array[Integer]
  # @rbs @pc: Integer
  # @rbs @carry: Integer
  # @rbs @nww: Integer
  # @rbs @r37: Integer
  # @rbs @steps: Integer
  # @rbs @mouse_buttons: Integer
  # @rbs @off_x: Integer
  # @rbs @off_y: Integer
  # @rbs @off_cx: Integer
  # @rbs @off_cy: Integer
  # @rbs @off_n: Integer
  # @rbs @keyset: Integer
  # @rbs @tick_disk: Integer
  # @rbs @tick_field: Integer
  # @rbs @tick_clock: Integer
  # @rbs @field: Integer
  # @rbs @fields: Integer
  # @rbs @sector: Integer
  # @rbs @xm: bool
  # @rbs @banks: Array[Array[Integer]]
  # @rbs @bankreg: Array[Integer]
  # @rbs @emem: Array[Integer]
  # @rbs @kq_w: Array[Integer]
  # @rbs @kq_m: Array[Integer]
  # @rbs @kq_d: Array[bool]
  # @rbs @kq_down_at: Array[Integer]
  # @rbs @kq_last: Integer
  # @rbs @kq_wait: Integer
  # @rbs @kq_off: Integer
  # @rbs @kq_nogate: bool
  # @rbs @gchar_at: Integer
  # @rbs @gchar_scan: Integer
  # @rbs @sq_at: Integer
  # @rbs @sq_scan: Integer


  attr_reader :mem, :ac, :disk, :steps, :keys
  attr_accessor :pc, :carry, :nww, :mouse_buttons, :trace
  attr_writer :keyset
  attr_accessor :r37

  def initialize(disk)
    @mem = Array.new(65536, 0)
    @ac = [0, 0, 0, 0]
    @pc = 0; @carry = 0
    @nww = 0x8000                          # 割り込みは止まった状態で始まる
    @r37 = 0                               # 時計の細かい部分（38.08µs ごとに 0o100 ずつ）と制御ビット
    @disk = disk
    @keys = [0, 0, 0, 0]                   # 押されているキーのビット（読むときに反転）
    @mouse_buttons = 0                     # 4 左（赤）、2 右（青）、1 中（黄）
    @off_x = 0; @off_y = 0; @off_cx = 0; @off_cy = 0; @off_n = 0   # host_mouse_to のマウスとカーソルの差
    @keyset = 0                            # 5 鍵のキーセット: 0o200（左端）… 0o10（右端）
    @steps = 0
    @tick_disk = 0; @tick_field = 0; @tick_clock = 0
    @field = 0
    @xm = false
    @banks = [@mem]
    @bankreg = Array.new(16, 0)
    @emem = @mem                           # エミュレータータスクのふだんのバンク（Alto I では常に @mem）
    @cap_at = -1; @cap_base = 0; @cap_bytes = []; @cap_dirty = false   # SMALLTALK-72 の写し取り（st72_capture_start）
    key_queue_init
  end

  # ---------- キーボードの変化の待ち行列 ----------
  # SMALLTALK-72 の GCHAR（GCHAR.SR）は、呼ばれたときに、前回からの変化のうち走査の順で最初の 1 つだけを拾う
  # （177034 の語 0→3、各語の上のビットから）。SMALLTALK が忙しくて変化が 2 つたまると、押した順ではなく
  # 走査の順で受け取られる（ball が abll に、Shift より前に ' が見つかって " が ' に）。そこで打鍵（貼り付け・
  # 手で打ったキー・--cmd）はすべてこの待ち行列を通し、フィールドごとに次の変化を 1 つずつ出す:
  #   ・前の変化から KEY_GAP フィールド以上たってから
  #   ・押したキーを離すのは、押してから KEY_HOLD フィールド以上たってから
  #   ・GCHAR が見つかれば、それが前の変化を受け取ってから（GCHAR の state がキーボードと同じになってから）。
  #     KEY_WAIT フィールド待っても受け取らなければ（忙しい・もう動いていない）、また受け取るようになるまで
  #     時間だけで進める
  #   ・SMALLTALK-72 の字の待ち行列に KEY_ROOM 字以上たまっている間は、キーを押す変化を出さない。
  #     SMALLTALK-72 では 60 Hz の割り込み（ALTINIT.SR の RKB）が GCHAR を呼び、拾った字を 64 語の輪の
  #     待ち行列（QUEUE、読む位置 PR・書く位置 PW）に入れる。評価で忙しくて読まれないまま 63 字たまると、
  #     その先の字は捨てられる（QUEUE FULL）。長い貼り付けや filin の後ろに貼った行で字が抜けるのはこのため。
  #     ESC は割り込みが待ち行列より先に調べるので止めない。KEY_STALL フィールドたっても空かなければ、
  #     もう読まないものとみなして出す
  KEY_GAP = 2; KEY_HOLD = 2; KEY_WAIT = 120; KEY_ROOM = 48; KEY_STALL = 36000

  def key_queue_init
    @kq_w = []; @kq_m = []; @kq_d = []
    @kq_down_at = Array.new(64, -100)
    @kq_last = -100; @kq_wait = 0; @kq_off = 0; @kq_nogate = false
    @gchar_at = -1; @gchar_scan = -1000
    @sq_at = -1; @sq_scan = -1000
  end

  # キーの変化を待ち行列の後ろに足す（w = 177034 からの語、m = ビット、down = 押すか）
  #: (Integer, Integer, bool) -> void
  def key_change(w, m, down)
    key_queue_init if @kq_w.nil?
    @kq_w << w; @kq_m << m; @kq_d << down
  end

  def key_queue_empty? = @kq_w.nil? || @kq_w.empty?

  # SMALLTALK-72 の GCHAR の state（直前に受け取ったキーボードの写し）の番地。無ければ -1
  #   GCHAR の定数の並び（nwds: 4, count, keym1: 177033, key, .statm1）で見つける。.statm1 は state-1 を持つ語を指す
  def gchar_state
    g = @gchar_at
    if g >= 0 && @mem[g] == 4 && @mem[g + 2] == 0o177033
      return (@mem[@mem[g + 4]] + 1) & M
    end
    return -1 if fields - @gchar_scan < 60                # 見つからなければ、探すのは 1 秒に 1 回
    @gchar_scan = fields
    @gchar_at = -1
    i = 0
    while i < 65530
      if @mem[i] == 4 && @mem[i + 2] == 0o177033
        @gchar_at = i
        return (@mem[@mem[i + 4]] + 1) & M
      end
      i += 1
    end
    -1
  end

  # SMALLTALK-72 の字の待ち行列にたまっている字の数。見つからなければ -1
  #   ALTINIT.SR の PR, PW, MODP（SIZQ = 100）, .QBASE, CTSESC（223）の並びで見つける
  def st72_queue_used
    q = @sq_at
    if q >= 0 && @mem[q + 2] == 0o100 && @mem[q + 4] == 0o223 && @mem[q] < 64 && @mem[q + 1] < 64
      return (@mem[q + 1] - @mem[q]) & 63
    end
    return -1 if fields - @sq_scan < 60                    # 見つからなければ、探すのは 1 秒に 1 回
    @sq_scan = fields
    @sq_at = -1
    i = 0
    while i < 65530
      if @mem[i + 2] == 0o100 && @mem[i + 4] == 0o223 && @mem[i] < 64 && @mem[i + 1] < 64 && @mem[@mem[i + 3]] != 0
        @sq_at = i
        return (@mem[i + 1] - @mem[i]) & 63
      end
      i += 1
    end
    -1
  end

  # ---------- SMALLTALK-72 の写し取り ----------
  # dispframe に足された文字と文字列を溜める（st72rb の Alt+C と同じ）。DSPCH.SR の DODSP は、受け取った値を
  #   まず静的変数 INPT に書く（STA 0,@.INPT）。その番地への書き込みを wr で見張る。
  #   INPT は DSPCH の静的変数の並び（STRMD = 400, BFCON = 10 …… SSTBL = 1, 5, 0）の中、並びの頭から 29 語目。
  #   値は小さな整数（SINTB〜MXNUM。文字コード）か、VMEM の番号。VMEM[x] は core[MEMBITS + x]（MEM.SR の LOAD）で、
  #   MEMBITS の番地は LOAD の 2 語目（LDA 3,MEMBITS）にある。LOAD の入口はページ 0 の 65 番地（SMALL.OPS）
  #   文字列は VMEM[x+1] が長さ、x+2 から 1 語に 2 字（READ.SR の SVALOC）。BS（010）は最後の 1 字を消す
  ST72_SINTB = 0o4012; ST72_MXNUM = 0o5013

  # 見つかれば写し取りを始めて true。SMALLTALK-72 でなければ false
  #: () -> bool
  def st72_capture_start
    at = -1
    i = 0
    while i < 65500
      if @mem[i + 3] == 0o400 && @mem[i + 4] == 0o10 && @mem[i + 23] == 1 && @mem[i + 24] == 5 && @mem[i + 25] == 0
        at = i + 29
        break
      end
      i += 1
    end
    load = @mem[0o65]
    w = @mem[(load + 1) & M]
    return false if at < 0 || (w & 0xFF00) != 0x3800        # LDA 3,（ページ 0 の番地）
    @cap_base = @mem[w & 0xFF]
    @cap_at = at; @cap_bytes = []; @cap_dirty = true
    true
  end

  def st72_capture_stop = (@cap_at = -1)
  def capturing? = @cap_at >= 0

  # 写し取った字（Alto の文字コード）。前に聞いてから変わっていなければ nil
  #: () -> Array[Integer]?
  def capture_take
    return nil unless @cap_dirty
    @cap_dirty = false
    @cap_bytes
  end

  #: (Integer) -> void
  def cap_put(v)
    if v >= ST72_SINTB && v <= ST72_MXNUM
      c = (v - ST72_SINTB - 128) & 0xFF
      if c == 0o10
        @cap_bytes.pop unless @cap_bytes.empty?
      else
        @cap_bytes << c
      end
    else
      p = (@cap_base + v) & M
      n = @mem[(p + 1) & M]
      if n > 0 && n < 4096
        k = 0
        while k < n
          w = @mem[(p + 2 + (k >> 1)) & M]
          @cap_bytes << (k.even? ? w >> 8 : w & 0xFF)
          k += 1
        end
      end
    end
    @cap_dirty = true
  end

  # ---------- Smalltalk-76 の貼り付け用の文字列（Scrap）----------
  #   Smalltalk-76（xmsmall.boot）の仮想記憶 OOZE では、主記憶にある物は常駐物の表 ROT（Resident Object
  #   Table）で oop から引く。ROT は 2 語の組の開番地ハッシュ表で、根のハッシュ h = ((oop & 0377) << 8) ^ oop、
  #   組の 1 語目は h の上位 5 ビット・再探索の回数（8〜10 ビット目）・印（4 = 中身を 2 語目にじかに持つ。
  #   下位 8 ビットが 0360 なら空き）、2 語目は物の番地（そのじかの中身）。再探索は h に RPCS を足す。
  #   oop >> 7 は Pclass で、Pclass の表 PM の 2 語ずつの 1 語目が（クラスの oop << 7）| 印 040（語の物）|
  #   大きさの符号（20 未満はそのバイト数。20 以上なら物の前の語に長さ）。どれも Hobbes の OOZE の読み手
  #   （github.com/pablomarx/Smalltalk76 の images/ooze.js）と、主記憶で確かめた値による。
  #   Scrap は TextImage のクラス変数で、その入れ物（ObjectReference、oop 026377）は中身を ROT にじかに持つ。
  #   中身は Paragraph（最初のフィールドが文字列）か String。番地と oop は setup が作る xmsmall.boot のもの
  ST76_ROT = 0o27560; ST76_PM = 0o13142; ST76_SCRAP = 0o26377
  ST76_OBJREF = 0o24; ST76_PARAGRAPH = 0o17; ST76_STRING = 0o601
  ST76_RPCS = [0, 13, 30, 49, 72, 101, 132, 169]

  # Smalltalk-76（xmsmall.boot）が動いているか（ROT の大きさと PM の先頭の目印）
  #: () -> bool
  def st76?
    @xm == true && @mem[ST76_ROT - 1] == 8192 && @mem[ST76_PM - 4] == 0o176000 && @mem[ST76_PM - 3] == 0o174000
  end

  # oop の ROT の組の番地。主記憶になければ -1
  #: (Integer) -> Integer
  def st76_rot(oop)
    h = ((oop & 0xFF) << 8) ^ oop
    i = 0
    while i < 8
      pa = ST76_ROT + (((h + ST76_RPCS[i]) * 2) & 8191)
      w = @mem[pa]
      return -1 if (w & 0xF0) == 0xF0
      return pa if (w & 0xF800) == (h & 0xF800) && ((w >> 8) & 7) == i
      i += 1
    end
    -1
  end

  #: (Integer) -> Integer
  def st76_pm(oop) = @mem[ST76_PM + 2 * (oop >> 7)]

  # 貼り付け用の文字列（Alto の文字コード）。Smalltalk-76 でないか、読めなければ nil
  #: () -> Array[Integer]?
  def st76_scrap
    return nil unless st76?
    e = st76_rot(ST76_SCRAP)
    return nil if e < 0 || (@mem[e] & 4) == 0 || (st76_pm(ST76_SCRAP) >> 7) != ST76_OBJREF
    v = @mem[e + 1]
    if (st76_pm(v) >> 7) == ST76_PARAGRAPH                # Paragraph なら、その text
      e = st76_rot(v)
      return nil if e < 0 || (@mem[e] & 4) != 0
      v = @mem[@mem[e + 1]]
    end
    pm = st76_pm(v)
    return nil if (pm >> 7) != ST76_STRING
    szc = pm & 0x1F
    e = st76_rot(v)
    return nil if e < 0
    if (@mem[e] & 4) != 0                                 # 2 字までなら ROT にじかに
      return nil if szc > 2
      w = @mem[e + 1]
      return szc == 0 ? [] : (szc == 1 ? [w >> 8] : [w >> 8, w & 0xFF])
    end
    p = @mem[e + 1]
    n = szc
    if szc >= 20
      n = @mem[(p - 1) & M]
      return nil if n > (1 << (szc - 16))
    end
    out = []
    k = 0
    while k < n
      w = @mem[(p + (k >> 1)) & M]
      out << (k.even? ? w >> 8 : w & 0xFF)
      k += 1
    end
    out
  end

  # 走っているプログラムが、これまでのキーの変化をすべて受け取ったか（GCHAR が無ければ常に真）
  def keys_taken?
    st = gchar_state
    return true if st < 0
    4.times { |w| return false if @mem[(st + w) & M] != ((~@keys[w]) & M) }
    true
  end

  #: (Integer) -> Integer
  def self.bit_index(m)
    b = 0
    b += 1 while b < 16 && (m >> b) != 1
    b
  end

  # フィールドごとに 1 回: 出してよければ次の変化を 1 つ出す
  def key_queue_field
    return if @kq_w.nil? || @kq_w.empty?
    # すでにその状態の変化（押されているキーを押す、など）は、間を置かずに捨てる
    while !@kq_w.empty? && (((@keys[@kq_w[0]] & @kq_m[0]) != 0) == @kq_d[0])
      @kq_w.shift; @kq_m.shift; @kq_d.shift
    end
    return if @kq_w.empty?
    f = fields
    return if f - @kq_last < KEY_GAP
    w = @kq_w[0]; m = @kq_m[0]; down = @kq_d[0]
    if down && !(w == 2 && m == 0x4000) && @kq_off < KEY_STALL && st72_queue_used >= KEY_ROOM
      @kq_off += 1
      return
    end
    if keys_taken?
      @kq_nogate = false
    elsif !@kq_nogate
      @kq_wait += 1
      return if @kq_wait < KEY_WAIT
      @kq_nogate = true
    end
    bi = w * 16 + Alto.bit_index(m)
    return if !down && f - @kq_down_at[bi] < KEY_HOLD
    @kq_w.shift; @kq_m.shift; @kq_d.shift
    if down
      @keys[w] |= m; @kq_down_at[bi] = f
    else
      @keys[w] &= ~m & M
    end
    @kq_last = f; @kq_wait = 0; @kq_off = 0
  end

  # ---------- Alto II XM（拡張メモリ）: 64K 語 × 4 バンク ----------
  #   177740+タスク番号 がバンクのレジスタ（ビット 2-3 = ふだんのバンク、0-1 = XMAR で使う別のバンク）
  #   Nova の段（エミュレーター・タスク 0）は自分のふだんのバンクを読み書きする（@emem）。
  #   ディスクはセクタ・タスク（4）のバンクで DCB を、語タスク（14）のバンクでデータを、
  #   表示は語タスク（9）のバンクでビットマップを読む。DCB の連鎖・カーソル・決まった番地はバンク 0
  def xm? = @xm == true
  # 3K RAM の機械（制御 RAM 3 バンク。Smalltalk-80 の fillRam が要る）。XM の上でだけ使う
  def three_k? = @three_k == true
  def enable_three_k
    enable_xm unless xm?
    @three_k = true
    @cram = cram + Array.new(4096 - cram.size, 0) if cram.size < 4096
  end
  def enable_xm
    @xm = true
    @banks = [@mem, Array.new(65536, 0), Array.new(65536, 0), Array.new(65536, 0)]
    set_bank(0, @bankreg[0])
  end

  # バンクのレジスタを書く（エミュレーターのものなら @emem を切り替える）
  #: (Integer, Integer) -> void
  def set_bank(task, v)
    @bankreg[task] = v & 0xF
    @emem = @banks[(@bankreg[0] >> 2) & 3] if task.zero?
  end

  # タスクのふだんのバンク（装置用）
  #: (Integer) -> Array[Integer]
  def task_mem(task) = @xm ? @banks[(@bankreg[task] >> 2) & 3] : @mem
  attr_reader :banks, :bankreg

  # マイクロコードの段のメモリ（XMAR なら別のバンク）
  #: (Integer, bool) -> Integer
  def mrd(a, ext)
    return rd(a) if a >= 0o177000                           # I/O の頁はバンクによらない
    @banks[ext ? (@bankreg[0] & 3) : ((@bankreg[0] >> 2) & 3)][a]
  end

  #: (Integer, Integer, bool) -> void
  def mwr(a, v, ext)
    return wr(a, v) if a >= 0o177000
    @banks[ext ? (@bankreg[0] & 3) : ((@bankreg[0] >> 2) & 3)][a] = v & M
  end

  # ---------- メモリ ----------
  def rd(a)
    return @emem[a] if a < 0o177000
    case a
    when 0o177030 then (~(@mouse_buttons | keyset)) & M    # マウスのボタンとキーセット（押すと 0）
    when 0o177034..0o177037 then (~@keys[a - 0o177034]) & M
    when 0o177740..0o177757 then @xm ? (0xFFF0 | @bankreg[a - 0o177740]) : @mem[a]
    else @xm ? 0 : @mem[a]                                 # 何もない I/O の番地は 0（XM のとき。ContrAlto と同じ）
    end
  end

  #: (Integer, Integer) -> void
  def wr(a, v)
    if a < 0o177000
      cap_put(v & M) if a == @cap_at                       # SMALLTALK-72 の写し取り（ふだんは @cap_at = -1）
      return @emem[a] = v & M
    end
    case a
    when 0o177030..0o177037 then nil
    when 0o177740..0o177757
      if @xm
        set_bank(a - 0o177740, v)
      else
        @mem[a] = v & M
      end
    else @mem[a] = v & M unless @xm                        # 何もない I/O の番地への書き込みは捨てる（XM のとき）
    end
  end

  # ---------- OS の時計（--clock-year） ----------
  # Alto の OS は、1901 年 1 月 1 日からの秒数を 0572（上位）と 0573（下位）に持ち、毎秒進める。本来は起動時に
  # ネットワークの時刻サーバーから取る。now は "月 日 時 分 秒"（その地の時刻）。年は year に置き換える
  # （Smalltalk-74 の時計 userclock.ft は 1977 年しか扱わず、ほかの年では Date not set と出す）。
  # 置き換えた年に 2 月 29 日が無ければ 28 日にする
  #: (Integer, String) -> void
  def set_os_clock(year, now)
    f = now.split(" ").map { |x| x.to_i }
    mdays = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
    mdays[1] = 29 if leap
    mon = f[0]; day = f[1]
    day = mdays[mon - 1] if day > mdays[mon - 1]
    days = 0
    y = 1901
    while y < year
      days += (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)) ? 366 : 365
      y += 1
    end
    i = 0
    while i < mon - 1
      days += mdays[i]
      i += 1
    end
    days += day - 1
    s = days * 86400 + f[2] * 3600 + f[3] * 60 + f[4]
    wr(0o572, (s >> 16) & M)
    wr(0o573, s & M)
  end

  # ---------- 起動: ディスクの 0 番セクタを読み、PC=1 から（NOVEM の DiskBoot と同じ効果） ----------
  def boot
    h, l, d = @disk.read_sector(0)
    @mem[0o402, 2] = h
    @mem[0o402, 8] = l
    @mem[1, 256] = d
    @mem[2] = 0o7400                       # 最初の DCB の状態（ブートブロックが言う「マイクロコードが上書き」）
    @mem[DASTART] = 0
    @nww = 0x8000
    @pc = 1
  end

  # ソフトウェア起動（SIO 100000）: 装置を止め、ディスクの 0 番セクタから起動し直す（メモリはそのまま）
  def soft_boot
    @dk = nil
    @mem[KBLK] = 0
    @mem[WWLOC] = 0; @mem[WWLOC + 1] = 0
    # RMR のビット 0 が 0 なら、エミュレータータスクは RAM のマイクロコードから始まる（RAMLOAD がそうする）
    @ram_mode = !@uc.nil? && (@uc.rmr & 1).zero? && cram.any? { |w| w != 0 }
    if @ram_mode
      @ram_starts = UCode.find_starts(cram)
      @hle_ok = nil                                        # NLRGCODE かどうかは最初に使うとき調べる
      $stderr.puts "Restarting in RAM microcode (START #{@ram_starts.map { |x| x.to_s(8) }.join(', ')})" if $VERBOSE
    end
    @uc.rmr = 0xFFFF if @uc
    boot
  end

  def fields = (@fields ||= 0)

  def ram_mode? = !!@ram_mode
  def self.crc32_words(ws)
    c = 0xFFFFFFFF
    ws.each do |w|
      4.times do |k|
        c ^= (w >> (24 - 8 * k)) & 0xFF
        8.times { c = (c & 1) != 0 ? (c >> 1) ^ 0xEDB88320 : c >> 1 }
      end
    end
    c ^ 0xFFFFFFFF
  end

  # 載っているのが NLRGCODE なら、その命令の一部を Ruby で直接行う（hle_anim.rb）
  def hle_ok?
    return @hle_ok unless @hle_ok.nil?
    @hle_ok = Alto.crc32_words(cram) == AnimHLE::NLRGCODE_CRC
  end
  def ucode = (@uc ||= UCode.new(self))

  # RAM のマイクロコードで 1 命令（START から START まで）。ROM にない命令（RAMTRAP に行くもの）に使う
  def ram_instruction(ia)
    @pc = ia
    cycles = ucode.run_instruction(:ram, @ram_starts[0], stops: @ram_starts)
    soft_boot if @uc.reset?
    account(cycles)
  end

  # 制御 RAM に何か載っているか（WRTRAM で変わったら数え直す）
  def cram_loaded?
    @cram_loaded = cram.any? { |w| w != 0 } if @cram_loaded.nil?
    @cram_loaded
  end

  # Alto II XM: PC の命令を ROM の START から、START（ROM、または RAM の中の START の写し）に戻るまで実行する
  def xm_instruction
    @ram_starts = UCode.find_starts(cram) if @ram_starts.nil? || @ram_starts_dirty
    @ram_starts_dirty = false
    cycles = ucode.run_instruction(:rom, 0o20, stops: UCode::ROM_START, stop_bank: :rom, ram_stops: @ram_starts)
    soft_boot if @uc.reset?
    account(cycles)
  end

  # ROM のマイクロコードで 1 命令（entry から START=20 まで）。Alto II XM の BITBLT に使う
  def rom_instruction(entry, ir)
    cycles = ucode.run_instruction(:rom, entry, stops: UCode::ROM_START, stop_bank: :rom, ir: ir)
    soft_boot if @uc.reset?
    account(cycles)
  end

  # 3K RAM の機械: 区切りで戻ってきたマイクロコードの続きを走らせる
  def resume_ucode
    cycles = @uc.resume
    soft_boot if @uc.reset?
    account(cycles)
  end

  # マイクロ命令の拍数を、装置の時間（Nova 命令の数）に直して進める
  #: (Integer) -> void
  def account(cycles)
    (cycles / 13).times do
      @steps += 1
      tick if (@steps & 0x3F).zero?
    end
  end

  # ---------- 実行 ----------
  def run(n)
    if @three_k                                # マイクロコードの区切りは 1 回で多くの命令分を進めるので、@steps で数える
      t = @steps + n
      step while @steps < t
    else
      n.times { step }
    end
  end

  def cram = (@cram ||= Array.new(1024, 0))   # 制御 RAM（Alto I は 1K 語 × 32 ビット。3K RAM の機械は 4K 分を持つ）
  # RDRAM・WRTRAM の AC1 → 制御 RAM の番地（3K では 010000・020000 の桁がバンク）
  #: (Integer) -> Integer
  def cram_index(a) = @three_k ? ((a & 0o1777) | ((a & 0o30000) >> 2)) : (a & 0o1777)
  def keyset = (@keyset ||= 0)             # 古い .snap には @keyset がない

  def sx(d) = d >= 0x80 ? d - 0x100 : d

  def step
    return resume_ucode if @uc&.suspended?
    @steps += 1
    tick if (@steps & 0x3F).zero?
    interrupt if @nww != 0 && @nww < 0x8000
    ia = @pc
    ir = rd(ia)
    @pc = (ia + 1) & M
    $stderr.puts format("%06o: %06o  %06o %06o %06o %06o c%d", ia, ir, *@ac, @carry) if @trace
    if ir >= 0x8000
      alu(ir)
    else
      case ir >> 13
      when 0, 1, 2 then mref(ir, ia)
      else special(ir, ia)
      end
    end
  end

  def ea(ir, ia)
    d = ir & 0xFF
    a = case (ir >> 8) & 3
        when 0 then d
        when 1 then ia + sx(d)
        when 2 then @ac[2] + sx(d)
        else @ac[3] + sx(d)
        end
    a &= M
    a = rd(a) if ir & 0x400 != 0          # Alto の間接は 1 段だけ
    a
  end

  def mref(ir, ia)
    a = ea(ir, ia)
    case ir >> 11
    when 0 then @pc = a                                    # JMP
    when 1 then @ac[3] = @pc; @pc = a                      # JSR
    when 2 then v = (rd(a) + 1) & M; wr(a, v); @pc = (@pc + 1) & M if v.zero?   # ISZ
    when 3 then v = (rd(a) - 1) & M; wr(a, v); @pc = (@pc + 1) & M if v.zero?   # DSZ
    when 4..7 then @ac[(ir >> 11) & 3] = rd(a)             # LDA
    else wr(a, @ac[(ir >> 11) & 3])                        # STA
    end
  end

  def alu(ir)
    s = @ac[(ir >> 13) & 3]
    di = (ir >> 11) & 3
    dd = @ac[di]
    c = case (ir >> 4) & 3
        when 0 then @carry
        when 1 then 0
        when 2 then 1
        else @carry ^ 1
        end
    case (ir >> 8) & 7
    when 0 then r = (~s) & M
    when 1 then r = (-s) & M; c ^= 1 if s.zero?
    when 2 then r = s
    when 3 then r = (s + 1) & M; c ^= 1 if s == M
    when 4 then t = dd + ((~s) & M); r = t & M; c ^= 1 if t > M
    when 5 then t = dd + ((~s) & M) + 1; r = t & M; c ^= 1 if t > M
    when 6 then t = dd + s; r = t & M; c ^= 1 if t > M
    else r = dd & s
    end
    case (ir >> 6) & 3
    when 1 then t = (r << 1) | c; c = r >> 15; r = t & M
    when 2 then t = r | (c << 16); c = r & 1; r = t >> 1
    when 3 then r = ((r & 0xFF) << 8) | (r >> 8)
    end
    skip = case ir & 7
           when 0 then false
           when 1 then true
           when 2 then c.zero?
           when 3 then c != 0
           when 4 then r.zero?
           when 5 then r != 0
           when 6 then c.zero? || r.zero?
           else c != 0 && r != 0
           end
    if ir & 8 == 0
      @ac[di] = r; @carry = c
    end
    @pc = (@pc + 1) & M if skip
  end

  # ---------- Alto 固有の命令（060000-077777） ----------
  def special(ir, ia)
    case ir & 0xFF00
    when 0x6000                                            # CYCLE
      n = ir & 0xF
      n = @ac[1] & 0xF if n.zero?
      v = @ac[0]
      @ac[0] = ((v << n) | (v >> (16 - n))) & M
    when 0x6200 then nopar(ir, ia)
    when 0x6900                                            # JSRII（PC 相対の二重間接）
      w = rd((ia + sx(ir & 0xFF)) & M)
      @ac[3] = @pc; @pc = rd(w)
    when 0x6A00                                            # JSRIS（AC2 相対の二重間接）
      w = rd((@ac[2] + sx(ir & 0xFF)) & M)
      @ac[3] = @pc; @pc = rd(w)
    when 0x6E00 then convert(ir)
    else trap(ir)
    end
  end

  def trap(ir)
    if @xm && cram_loaded?                                 # Alto II XM: ROM の振り分けどおりに（RAM へ行く命令も）
      @pc = (@pc - 1) & M
      return xm_instruction
    end
    if @ram_mode                                           # RAM のマイクロコードが受け持つ命令
      return if hle_ok? && anim_hle(ir)                    #   よく使うものは Ruby で直接（hle_anim.rb）
      return ram_instruction((@pc - 1) & M)
    end
    wr(TRAPPC, @pc)
    @pc = rd(0o530 + ((ir >> 8) & 0o37))
  end

  def nopar(ir, ia)
    case ir & 0xFF
    when 0o0 then @nww |= 0x8000                           # DIR
    when 0o1 then @nww &= 0x7FFF; interrupt                # EIR
    when 0o2 then @pc = rd(PCLOC); @nww &= 0x7FFF; interrupt   # BRI
    when 0o3 then @ac[0] = rd(RTC); @ac[1] = @r37          # RCLK
    when 0o4                                               # SIO（Ethernet はない）。AC0 の最上位ビットはソフトウェア起動
      boot_now = (@ac[0] & 0x8000) != 0
      @ac[0] = 0
      soft_boot if boot_now
    when 0o5                                               # BLT（マイクロコードどおり先読みするので、終わると AC0 は最後の語+1）
      loop do
        @ac[0] = (@ac[0] + 1) & M
        v = rd(@ac[0])
        break if @ac[3].zero?
        @ac[3] = (@ac[3] + 1) & M
        wr((@ac[1] + @ac[3]) & M, v)
      end
    when 0o6                                               # BLKS
      while @ac[3] != 0
        @ac[3] = (@ac[3] + 1) & M
        wr((@ac[1] + @ac[3]) & M, @ac[0])
      end
    when 0o7 then @r37 |= @ac[0]                           # SIT
    when 0o13                                              # DIRS
      @pc = (@pc + 1) & M if (@nww & 0x8000).zero?
      @nww |= 0x8000
    when 0o14 then @ac[0] = @xm ? 0o30003 : 0o10003        # VERS（Alto I / Alto II XM）
    when 0o20                                              # MUL
      v = @ac[1] * @ac[2] + @ac[0]
      @ac[0] = (v >> 16) & M; @ac[1] = v & M
    when 0o21                                              # DIV
      if @ac[0] < @ac[2]
        n = (@ac[0] << 16) | @ac[1]
        @ac[1] = (n / @ac[2]) & M; @ac[0] = (n % @ac[2]) & M
        @pc = (@pc + 1) & M
      end
    when 0o11                                              # RDRAM: AC1 の 02000 が 0 なら下半分、1 なら上半分（04000 は ROM）
      a = @ac[1]
      w = (a & 0o4000).zero? ? cram[cram_index(a)] : 0
      @ac[0] = (a & 0o2000).zero? ? (w & M) : (w >> 16)
    when 0o12                                              # WRTRAM: 上半分 AC0、下半分 AC3
      cram[cram_index(@ac[1])] = (@ac[0] << 16) | @ac[3]
      @uc&.invalidate_ram(cram_index(@ac[1]))
      @cram_loaded = nil; @ram_starts_dirty = true
    when 0o10                                              # JMPRAM: RAM の AC1 番地からマイクロコードを走らせ、START に戻るまで
      if @three_k                                          # 3K: どのバンクへ跳ぶかは ROM のマイクロコードの SWMODE に任せる
        @pc = ia
        return xm_instruction
      end
      stops = @ram_mode ? @ram_starts : UCode::ROM_START
      cycles = ucode.run_instruction(:ram, @ac[1] & 0o1777, stops: stops, stop_bank: @ram_mode ? :ram : :rom)
      soft_boot if @uc.reset?
      account(cycles)
    when 0o24                                              # BITBLT（Alto II の ROM のマイクロコードで）
      raise Unimpl, format("BITBLT at %06o", ia) unless @xm
      rom_instruction(0o124, ir)
    when 0o25                                              # XMLDA: AC0 ← 別のバンクの @AC1
      raise Unimpl, format("XMLDA at %06o", ia) unless @xm
      @ac[(ir >> 11) & 3] = mrd(@ac[1], true)
    when 0o26                                              # XMSTA: 別のバンクの @AC1 ← AC0
      raise Unimpl, format("XMSTA at %06o", ia) unless @xm
      mwr(@ac[1], @ac[(ir >> 11) & 3], true)
    else trap(ir)
    end
  end

  # CONVERT（文字の走査変換）: AC0 = 書く先の語番地 − NWRDS、AC3 = フォントの文字ポインタの番地、
  #   AC2+disp → [NWRDS, DBA]。字の記述子 P = AC3 + mem[AC3]: mem[P] = XW、mem[P+1] = HD<<8 | XH、
  #   字の行は P−XH .. P−1。DBA&17 だけ右へずらして書く（MASKTAB の面は OR、面が 0 なら置き換え）。
  #   終わると AC3 = XW>>1、AC1 = DBA&17。拡張のない字（XW が奇数）ならスキップ。
  def convert(ir)
    blk = (@ac[2] + sx(ir & 0xFF)) & M
    nwrds = rd(blk)
    dba = rd((blk + 1) & M) & 0o17
    p = (@ac[3] + rd(@ac[3])) & M
    w1 = rd((p + 1) & M)
    hd = w1 >> 8; xh = w1 & 0xFF
    dwax = (@ac[0] + hd * nwrds) & M
    mask = rd(MASKTAB + dba)
    rot = (dba + 1) & 15
    xh.times do |k|
      w = rd((p - xh + k) & M)
      dwax = (dwax + nwrds) & M
      cy = rot.zero? ? w : ((w << rot) | (w >> (16 - rot))) & M
      if mask.zero?
        wr(dwax, cy)
      else
        wr(dwax, rd(dwax) | (cy & mask))
        sec = cy & ~mask & M
        wr((dwax + 1) & M, rd((dwax + 1) & M) | sec) if sec != 0
      end
    end
    xw = rd(p)
    @ac[1] = dba
    @ac[3] = xw >> 1
    @carry = xw & 1
    @pc = (@pc + 1) & M if (xw & 1) != 0
  end

  # ---------- 割り込み（INTCODE） ----------
  def interrupt
    return if @nww >= 0x8000
    ww = @emem[WWLOC] | @nww
    sad = @emem[WWLOC + 1] & ww                             # ACTIVE ∧ 待っているもの
    if sad.zero?
      @emem[WWLOC] = ww
      @nww = 0
      return
    end
    @emem[PCLOC] = @pc
    ch = 0
    ch += 1 while (sad & (1 << ch)).zero?
    @pc = @emem[PCLOC + 1 + ch]
    @emem[WWLOC] = ww & ~(1 << ch) & M
    @nww = 0x8000                                          # 受けたら止める（BRI で戻す）
  end

  def wake(bits)
    return if bits == 0
    @nww |= bits & 0x7FFF
    @uc.r4_or(bits & 0x7FFF) if @uc_live                  # マイクロコードの途中なら、その NWW（R4）にも立てる
  end

  # マイクロコードを走らせている途中でも、装置の時間を進める。
  #   実機ではマイクロコードの最中にも時間は進み、割り込みは NWW（R4）に立つ。Smalltalk-76 のマイクロコードは
  #   それを見て、番地 2 から再開するように Nova へ戻る（そこで Ctrl+C などの割り込みが Smalltalk に届く）。
  #   時間を止めたままだと、その道を通らない。進め方は account と同じ（13 拍で 1 命令、64 命令ごとに tick）で、
  #   tick の時刻だけが実行の途中に来る。R37（時計）はマイクロコードの側が持っているので受け渡す
  #: () -> Integer
  def cycles_to_tick
    13 * (64 - (@steps & 0x3F))
  end

  #: (Integer, Integer) -> Integer
  def ucode_time(r37, n)
    @r37 = r37
    @steps += n
    tick
    @r37
  end

  #: (bool) -> void
  def uc_live=(v)
    @uc_live = v
  end

  # ---------- 時の流れ（64 命令ごと） ----------
  # 実機の Alto はおよそ毎秒 40 万命令。64 命令 ≈ 160µs として装置を進める
  def tick
    # 実時間時計: 38.08µs ごとに R37 を 0o100 進め、桁あふれで RTC を 1 つ進める
    t = @r37 + 4 * 0o100
    if t > M
      @mem[RTC] = (@mem[RTC] + 1) & M
    end
    @r37 = t & M
    # 間隔タイマ
    if (@r37 & 1) != 0 && ((@r37 ^ @mem[ITTIM]) & 0o177700).zero?
      @mem[ITQUAN] = @r37 & 0o177700
      wake(@mem[ITQUAN + 1])
      @r37 &= ~1 & M
    end
    # ディスク: 約 3.3ms ごとに 1 セクタ
    @tick_disk += 1
    if @tick_disk >= 20
      @tick_disk = 0
      disk_sector
    elsif @tick_disk == 10
      disk_half
    end
    # 表示: 約 16.7ms ごとに 1 フィールド
    @tick_field += 1
    if @tick_field >= 100
      @tick_field = 0
      @field ^= 1
      @fields = fields + 1                                 # これまでのフィールド数（実機の速さに合わせるのに使う）
      wake(@mem[DASTART + 1])                              # 垂直帰線の割り込み
      key_queue_field
      @on_field&.call
    end
  end

  def on_field(&b) = @on_field = b

  # ---------- ディスク（セクタ・タスクと語タスクの効果） ----------
  #   セクタの始めにヘッダ・ラベル・データをまとめて運び、半セクタ後に状態を書いて次の DCB へ進む。
  #   状態の語: (セクタ<<12)|07400|完了コード（0 正常、1 装置の誤り、2 照合の誤り、3 不正なセクタ）。
  #   ブートローダは、ラベルが届いた時点で次の DCB を用意して連鎖に足す（データの転送中に）。その間を空けておく。
  #   データを半セクタ後まで遅らせてはいけない：Smalltalk 自身のディスク処理（SMDSK.SR の NCHECK）は、
  #   読みのとき「ラベルの最初の語（NEXTP）が埋まったら、データは追って届くので先へ進む」作りで、
  #   1 ページの読みならそこで呼び出し元へ戻り、呼び出し元はすぐにバッファを読み始める。実機ではデータは
  #   語ごとに Nova より速く届くので間に合うが、まとめて半セクタ後に書くと古い中身を読んでしまう
  #   （junta の後の t が ST8.AL を見つけられず、空のファイルを作ってしまう原因）。
  def disk_sector
    km = task_mem(4)
    @sector = ((@sector || 0) + 1) % 12
    wake(km[KBLK + 3])                                   # セクタ割り込み
    return if @dk
    dcb = km[KBLK]
    if dcb.zero?
      km[KBLK + 1] = (@sector << 12) | 0o7400
      return
    end
    st = disk_begin(dcb) || disk_data(dcb)                 # データもここで運ぶ（上の注を参照）
    @dk = [dcb, st]                                        # 状態を書くのは半セクタ後
  end

  def disk_half
    return unless @dk
    dcb, st = @dk; @dk = nil
    st ||= disk_data(dcb)                                  # 古い .snap（@dk が番地だけ）のときはここで運ぶ
    disk_finish(dcb, st)
  end

  def disk_finish(dcb, st)
    km = task_mem(4)
    status, ok = st
    km[(dcb + 1) & M] = status.to_i                      # .to_i は Spinel 向け（disk_record の注を参照）
    if ok
      wake(km[(dcb + 6) & M])
      km[KBLK] = km[dcb]
    else
      wake(km[(dcb + 7) & M])
      km[KBLK] = 0
    end
  end

  def disk_decode(dcb)
    km = task_mem(4)
    cmd = km[(dcb + 2) & M]
    da = km[(dcb + 9) & M]
    da ^= 2 if (cmd & 1) != 0
    sec = da >> 12
    cyl = (da >> 3) & 0o777; head = (da >> 2) & 1
    # 状態は次のセクタの始めに書かれるので、セクタの欄は (sec+1) mod 12（古い OS はこれを照合する）
    [cmd, da, sec, (cyl * 2 + head) * 12 + sec, (((sec + 1) % 12) << 12) | 0o7400]
  end

  # ヘッダとラベル。最後まで済んだ（または誤り）なら [状態, 成功か]、データが残るなら nil
  def disk_begin(dcb)
    km = task_mem(4)
    cmd, da, sec, vda, base = disk_decode(dcb)
    km[KBLK + 2] = da.to_i
    return [base | 0o3, false] if (cmd & 0xFF00) != 0o44000 || sec > 13
    return [base | 0o40 | 0o1, false] if (da & 2) != 0      # 2 台目はない（NOTREADY）
    return [base, true] if (da & 1) != 0              # 原点への seek だけ
    return [base, true] if (cmd & 2) != 0             # 転送なし（seek だけ。KADR の 2 のビット）
    return [base | 0o200 | 0o1, false] if vda >= @disk.nsectors   # SEEKFAIL
    r = disk_record(dcb, vda, 0, 2, 3, (cmd >> 6) & 3) || disk_record(dcb, vda, 1, 8, 4, (cmd >> 4) & 3)
    r ? [base | r, false] : nil
  end

  def disk_data(dcb)
    cmd, _da, _sec, vda, base = disk_decode(dcb)
    r = disk_record(dcb, vda, 2, 256, 5, (cmd >> 2) & 3)
    r ? [base | r, false] : [base, true]
  end

  # 1 つのレコードを運ぶ。誤りなら状態の下位ビット、よければ nil
  def disk_record(dcb, vda, ri, len, off, act)
    addr = task_mem(4)[(dcb + off) & M]
    dm = task_mem(14)
    dsk = @disk.sector(vda)[ri]
    case act
    # .to_i: Spinel で、型の決まった配列へ箱入りの値をブロックの中から入れると 0 になるのを避ける
    when 0 then len.times { |k| dm[(addr + k) & M] = dsk[k].to_i }
    when 1
      len.times do |k|
        m = dm[(addr + k) & M]
        if m.zero? then dm[(addr + k) & M] = dsk[k].to_i
        elsif m != dsk[k] then return 0o2
        end
      end
    else
      len.times { |k| dsk[k] = dm[(addr + k) & M] }
      @disk.dirty!(vda)
    end
    nil
  end

  # ---------- 表示: DCB の連鎖を 606×808 の絵にする ----------
  #   DCB: [次, 1 語目（bit0 低解像度・bit1 白黒反転・bit2-7 HTAB・bit8-15 NWRDS）, ビットマップ, 走査線数/2]
  DISP_W = 606; DISP_H = 808
  # 表示のビットマップを読むバンク（Alto II XM: 表示の語タスク＝タスク 9 のふだんのバンク）
  def display_mem = @xm ? @banks[(@bankreg[9] >> 2) & 3] : @mem

  def render(bm)
    bm.clear
    y = 0
    vm = display_mem
    d = @mem[DASTART]
    guard = 0
    last_inv = false
    inv_line = Array.new(DISP_H, false)            # その行の帯が白黒反転か（カーソルの色に使う）
    while d != 0 && y < DISP_H && (guard += 1) < 1000
      w1 = @mem[(d + 1) & M]; addr = @mem[(d + 2) & M]; n = @mem[(d + 3) & M] * 2
      low = (w1 & 0x8000) != 0; inv = (w1 & 0x4000) != 0
      htab = (w1 >> 8) & 0o77; nw = w1 & 0xFF
      last_inv = inv
      n.times do |line|
        break if y >= DISP_H
        inv_line[y] = inv
        fill_row(bm, y) if inv                     # 反転の帯は、データのないところ（HTAB の余白・右の残り）も黒
        src = low ? line / 2 : line
        if nw > 0
          nw.times do |k|
            word = vm[(addr + src * nw + k) & M]
            word ^= M if inv
            16.times do |b|
              x0 = (htab * 16 + k * 16 + b) * (low ? 2 : 1)
              mode = (word >> (15 - b)) & 1 == 1 ? :or : :erase
              next if mode == :erase && !inv
              bm.plot(x0, y, mode); bm.plot(x0 + 1, y, mode) if low
            end
          end
        end
        y += 1
      end
      d = @mem[d]
    end
    # 連鎖が終わった後の行は、最後の帯の白黒のまま（表示の制御は次の切り替えまで白黒を保つ。ContrAlto と同じ）
    while y < DISP_H
      inv_line[y] = last_inv
      fill_row(bm, y) if last_inv
      y += 1
    end
    # カーソル（16×16）: 表示のデータに OR する（実機・ContrAlto と同じ）。その行の帯のインクの色で描く
    cx = @mem[CURLOC]; cy = @mem[CURLOC + 1]
    cx -= 0x10000 if cx >= 0x8000; cy -= 0x10000 if cy >= 0x8000
    16.times do |r|
      word = @mem[CURMAP + r]; yy = cy + r
      next if word.zero? || yy < 0 || yy >= DISP_H
      mode = inv_line[yy] ? :erase : :or
      16.times { |b| bm.plot(cx + b, yy, mode) if (word >> (15 - b)) & 1 == 1 }
    end
  end

  #: (untyped, Integer) -> void
  def fill_row(bm, y)
    w = bm.wpl
    w.times { |i| bm.words[y * w + i] = M }
  end

  # マウスの位置（マイクロコードが 424/425 に書く）
  def mouse_to(x, y)
    @mem[MOUSELOC] = x & M; @mem[MOUSELOC + 1] = y & M
  end

  # 窓の上のマウスの位置（Alto の画面の座標）へ動かす。マウスの位置とカーソルの位置の差を見て、
  #   差が同じまま続いたらそれを引いてから入れる。Smalltalk-80 は画面の上の 80 本を空けて表示し、
  #   カーソルをマウスの位置 + 80 に置く（実機のマウスは相対的に動くので困らない）。差を引かないと、
  #   窓のポインターと Alto のカーソルが 80 本ずれる。ほかのプログラムでは差は 0 のまま
  #: (Integer, Integer) -> void
  def host_mouse_to(x, y)
    @off_n = 0 if @off_n.nil?                  # .snap（Marshal）から戻したときはまだない
    @off_x = 0 if @off_x.nil?; @off_y = 0 if @off_y.nil?
    dx = ((@mem[MOUSELOC + 2] - @mem[MOUSELOC] + 0x8000) & M) - 0x8000
    dy = ((@mem[MOUSELOC + 3] - @mem[MOUSELOC + 1] + 0x8000) & M) - 0x8000
    if dx == @off_cx && dy == @off_cy
      @off_n += 1
    else
      @off_cx = dx; @off_cy = dy; @off_n = 1
    end
    if @off_n >= 3 && dx.abs < DISP_W && dy.abs < DISP_H   # 3 回続けて同じ差なら採る（動いている最中の遅れは揃わない）
      @off_x = dx; @off_y = dy
    end
    mouse_to([x - @off_x, 0].max, [y - @off_y, 0].max)
  end
end

# ContrAlto の Diablo 31 イメージ: セクタごとに 267 語（リトルエンディアン）= 詰め物 1・ヘッダ 2・ラベル 8・データ 256
class DiabloImage
  # @rbs @secs: Array[Array[Array[Integer]]]

  SECW = 267
  attr_reader :path
  def initialize(path)
    @path = path
    raw = File.binread(path).unpack("v*")
    @secs = raw.each_slice(SECW).map { |s| [s[1, 2], s[3, 8], s[11, 256]] }
    @dirty = {}
  end
  def nsectors = @secs.size
  # このディスクから起動する OS の版（OS Version 20/16 なら 20、互換版 16 は os_minor）。1975 年の OS のように
  #   版の語がないときは 0。0 番セクタは起動ファイル（Sys.Boot）のデータの 1 ページ目で、ラベルの先頭の語が
  #   次のページを指す。版の 2 語はファイルの 64732 語目（253 ページ目の 220・221 語目）にある
  def os_word(i)
    v = 0
    252.times do
      n = @secs[v][1][0]
      return -1 if n == 0
      v = ((((n >> 3) & 0o777) * 2 + ((n >> 2) & 1)) * 12 + ((n >> 12) & 0o17))
      return -1 if v >= @secs.size
    end
    @secs[v][2][220 + i]
  end
  def os_major
    maj = os_word(0); min = os_word(1)
    maj >= 1 && maj <= 63 && min >= 0 && min <= maj ? maj : 0
  end
  def os_minor = os_major > 0 ? os_word(1) : 0
  # Alto II XM で動かすべきディスクか: 新しい OS（版 13 以上。OS 18/16・20/16 は BITBLT を使い、Smalltalk-76 は
  #   拡張メモリを使う）か、Diablo 44（Alto II の機種）。1975 年の OS と OS 12 以前は Alto I（SMALLTALK-72 の
  #   RAMLOAD するマイクロコードは Alto I 用）
  def wants_xm? = os_major >= 13 || nsectors > 4872
  # 3K RAM の機械で動かすべきディスクか: Smalltalk-80 のマイクロコードを載せる fillRam.run がある
  def wants_three_k? = has_file?("fillram.run")
  # この名前（大文字小文字を区別しない）のファイルがあるか。リーダーページの 6 語目からの BCPL 文字列で探す
  #: (String) -> bool
  def has_file?(name)
    want = name.downcase + "."
    @secs.each do |sec|
      d = sec[2]
      len = d[6] >> 8
      next if len != want.size
      ok = true
      k = 1
      while k <= len && ok
        w = d[6 + k / 2]
        c = k.even? ? w >> 8 : w & 0xFF
        c += 32 if c >= 65 && c <= 90
        ok = false if c != want.getbyte(k - 1)
        k += 1
      end
      return true if ok
    end
    false
  end
  def sector(v) = @secs[v]
  def read_sector(v) = @secs[v].map(&:dup)
  def dirty!(v) = @dirty[v] = true
  def dirty? = !@dirty.empty?
  def save(path = @path)
    out = @secs.flat_map { |h, l, d| [0] + h + l + d }
    File.binwrite(path, out.pack("v*"))
    @dirty.clear
  end
end
