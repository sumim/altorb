# alto_typist.rb - typing on the Alto keyboard: Alto key positions, characters -> keys, and Typist,
#   which queues key changes on Alto#key_change. Shared by altospin (Spinel) and autotype.rb (CRuby and
#   Spinel). Written in the subset Spinel compiles, with its type annotations (#: and # @rbs lines;
#   comments to CRuby). Moved here from spinel/altospin.rb unchanged.

# 打つキー 1 つ（Alto のキーの名前と、Shift・CTRL を伴うか）
class Stroke
  attr_reader :name, :shift, :ctrl
  # @rbs @name: String
  # @rbs @shift: bool
  # @rbs @ctrl: bool

  #: (String, bool, bool) -> void
  def initialize(name, shift, ctrl)
    @name = name; @shift = shift; @ctrl = ctrl
  end
end

module Kbd
  # Alto のキーの位置（177034+語, ビット）。alto_kbd.rb の K と同じ（名前だけ文字列にした）
  K = {
    "5" => [0, 0x8000], "4" => [0, 0x4000], "6" => [0, 0x2000], "e" => [0, 0x1000], "7" => [0, 0x0800],
    "d" => [0, 0x0400], "u" => [0, 0x0200], "v" => [0, 0x0100], "0" => [0, 0x0080], "k" => [0, 0x0040],
    "-" => [0, 0x0020], "p" => [0, 0x0010], "/" => [0, 0x0008], "\\" => [0, 0x0004], "LF" => [0, 0x0002],
    "BS" => [0, 0x0001],
    "3" => [1, 0x8000], "2" => [1, 0x4000], "w" => [1, 0x2000], "q" => [1, 0x1000], "s" => [1, 0x0800],
    "a" => [1, 0x0400], "9" => [1, 0x0200], "i" => [1, 0x0100], "x" => [1, 0x0080], "o" => [1, 0x0040],
    "l" => [1, 0x0020], "," => [1, 0x0010], "'" => [1, 0x0008], "]" => [1, 0x0004], "BMID" => [1, 0x0002],
    "BTOP" => [1, 0x0001],
    "1" => [2, 0x8000], "ESC" => [2, 0x4000], "TAB" => [2, 0x2000], "f" => [2, 0x1000], "CTRL" => [2, 0x0800],
    "c" => [2, 0x0400], "j" => [2, 0x0200], "b" => [2, 0x0100], "z" => [2, 0x0080], "LSHIFT" => [2, 0x0040],
    "." => [2, 0x0020], ";" => [2, 0x0010], "RET" => [2, 0x0008], "ARROW" => [2, 0x0004], "DEL" => [2, 0x0002],
    "r" => [3, 0x8000], "t" => [3, 0x4000], "g" => [3, 0x2000], "y" => [3, 0x1000], "h" => [3, 0x0800],
    "8" => [3, 0x0400], "n" => [3, 0x0200], "m" => [3, 0x0100], "LOCK" => [3, 0x0080], " " => [3, 0x0040],
    "[" => [3, 0x0020], "=" => [3, 0x0010], "RSHIFT" => [3, 0x0008], "BBOT" => [3, 0x0004]
  }

  # SDL のスキャンコード（USB HID の位置）→ Alto のキー
  SCAN = {
    40 => "RET", 88 => "RET", 41 => "ESC", 42 => "BS", 43 => "TAB", 44 => " ", 45 => "-", 46 => "=",
    47 => "[", 48 => "]", 49 => "\\", 50 => "]", 135 => "\\", 137 => "\\", 51 => ";", 52 => "'",
    54 => ",", 55 => ".", 56 => "/", 76 => "DEL", 80 => "ARROW", 81 => "LF",
    58 => "BTOP", 59 => "BMID", 60 => "BBOT", 225 => "LSHIFT", 229 => "RSHIFT", 224 => "CTRL", 228 => "CTRL"
  }
  LETTERS = "abcdefghijklmnopqrstuvwxyz"
  DIGITS = "1234567890"
  LETTERS.each_char.with_index { |c, i| SCAN[4 + i] = c }
  DIGITS.each_char.with_index { |c, i| SCAN[30 + i] = c }
  KEYSET = { 62 => 0o200, 63 => 0o100, 64 => 0o40, 65 => 0o20, 66 => 0o10 }   # F5〜F9
  LOCK_SCAN = [57, 61]
  F11 = 68; F12 = 69
  V_SCAN = 25; INSERT_SCAN = 73; C_SCAN = 6; X_SCAN = 27
  MODIFIER_SCAN = [226, 230, 227, 231]       # Alt・Cmd/Win（Alto にない）

  # ASCII の文字（Alto のキーの刻印）
  PLAIN = "abcdefghijklmnopqrstuvwxyz0123456789-/\\,'][.;= "
  SHIFTED = { "!" => "1", "@" => "2", "#" => "3", "$" => "4", "%" => "5", "~" => "6", "&" => "7", "*" => "8",
              "(" => "9", ")" => "0", "`" => "-", "+" => "=", "{" => "[", "}" => "]", ":" => ";", "\"" => "'",
              "<" => ",", ">" => ".", "?" => "/", "|" => "\\" }

  #: (String) -> Stroke?
  def self.for_char(ch)
    return Stroke.new("RET", false, false) if ch == "\r"
    return Stroke.new("LF", false, false) if ch == "\n"
    return Stroke.new("BS", false, false) if ch == "\b"
    return Stroke.new("ESC", false, false) if ch == "\e"
    return Stroke.new("TAB", false, false) if ch == "\t"
    return Stroke.new("DEL", false, false) if ch == "\x7f"
    return Stroke.new("ARROW", false, false) if ch == "_"
    return Stroke.new("ARROW", true, false) if ch == "^"
    return Stroke.new(ch, false, false) if PLAIN.include?(ch)
    o = ch.ord                         # ほかの制御文字（1〜26）は Ctrl＋英字（Smalltalk-76 の記号。Ctrl+G で ◦ など）
    return Stroke.new((o + 96).chr, false, true) if o >= 1 && o <= 26
    low = ch.downcase
    return Stroke.new(low, true, false) if low != ch && LETTERS.include?(low)
    s = SHIFTED[ch]
    s ? Stroke.new(s, true, false) : nil
  end

  # GCHAR.SR の表（キー, Shift なし, Shift あり）。貼り付けで文字コード → キーに使う
  GCHAR = [
    ["5", 0o65, 0o45], ["4", 0o64, 0o44], ["6", 0o66, 0o176], ["7", 0o67, 0o46],
    ["0", 0o60, 0o51], ["-", 0o55, 0o140], ["/", 0o57, 0o77], ["\\", 0o134, 0o174],
    ["LF", 0o12, 0o22], ["BS", 0o10, 0o20], ["3", 0o63, 0o43], ["2", 0o62, 0o100],
    ["9", 0o71, 0o50], [",", 0o54, 0o74], ["'", 0o47, 0o42], ["]", 0o135, 0o175],
    ["BMID", 0o34, 0o35], ["BTOP", 0o36, 0o37], ["1", 0o61, 0o41], ["ESC", 0o33, 0o23],
    ["TAB", 0o11, 0o21], [".", 0o56, 0o76], [";", 0o73, 0o72], ["RET", 0o15, 0o25],
    ["ARROW", 0o137, 0o136], ["DEL", 0o177, 0o27], ["8", 0o70, 0o52], [" ", 0o40, 0o30],
    ["[", 0o133, 0o173], ["=", 0o75, 0o53], ["BBOT", 0o31, 0o32]
  ]

  #: () -> Hash[Integer, Stroke]
  def self.build_by_code
    h = {}
    rows = GCHAR.map { |r| [r[0].to_s, r[1].to_i, r[2].to_i] }
    LETTERS.each_char { |c| rows << [c, c.ord, c.upcase.ord] }
    rows.each do |r|
      name = r[0].to_s; plain = r[1].to_i; shifted = r[2].to_i
      h[plain] = Stroke.new(name, false, false) unless h.key?(plain)
      h[shifted] = Stroke.new(name, true, false) unless h.key?(shifted)
    end
    h.keys.each do |c|
      st = h[c]
      h[c + 0o200] = Stroke.new(st.name, st.shift, true) if c < 0o200 && !h.key?(c + 0o200)
    end
    # 制御文字 1〜26 は、手で打つときと同じ Ctrl＋英字で打つ（BS・TAB・LF・Return は除く）。
    #   GCHAR の表だけで引くと、⦂（3）と ⚿（11）は打つキーが無くて落ち、⒮（19）は Shift+ESC になって
    #   SMALLTALK-72 では下位の対話ウインドウを開いてしまう（ALTINIT.SR の RKB は 023 を割り込みに使う）
    (1..26).each { |c| h[c] = Stroke.new((c + 96).chr, false, true) unless [8, 9, 10, 13].include?(c) }
    h
  end
  BY_CODE = build_by_code

  # 貼り付け: 表示用の Unicode（ブックマークレットの流儀）→ 打つキーのコード。alto_text.rb の from_disp_file と
  #   同じだが、全角の ！（SMALLTALK-72 の doit。画面の字は 036）だけは、それを出す LF キー（10）を打つ。
  #   改行は Return（13）のままなので、何行にもわたる式は ！ を置いたところで評価される
  TO_ALTO = {
    0x21D1 => [33], 0x2222 => [37], 0x15C9 => [37], 0x261E => [34], 0x2190 => [95], 0x21D2 => [63],
    0x003F => [126], 0x25CB => [38], 0x263A => [64], 0x2982 => [3], 0x26BF => [11], 0x24AE => [19],
    0x00AF => [21], 0xFF01 => [10], 0x2264 => [1], 0x2265 => [26], 0x2260 => [14], 0x2295 => [38, 43], 0x229B => [38, 42], 0x2296 => [38, 45], 0x2298 => [38, 47]
  }

  #: (String) -> Array[Integer]
  def self.paste_codes(text)
    out = []
    bad = 0
    prev_cr = false
    text.each_char do |ch|
      o = ch.ord
      if o == 0xFEFF
        next
      elsif o == 13
        out << 13 unless out.last == 10
      elsif o == 10
        out << 13 unless prev_cr || out.last == 10   # ！ の直後の改行は打たない（doit で行が改まる）
      elsif (m = TO_ALTO[o])
        m.each { |c| out << c }
      elsif o >= 0xE000 && o < 0xE020
        out << o - 0xE000
      elsif o < 0x80
        out << o
      else
        out << 126; bad += 1
      end
      prev_cr = o == 13
    end
    $stderr.puts "Paste: #{bad} characters not in the Alto character set were typed as ~" if bad > 0
    out.select { |c| c != 0 && c != 0o24 }
  end

  # 写し取り: Alto の文字コード → 表示用の Unicode（UTF-8、改行 LF）。alto_text.rb の to_disp_file と同じ対応
  #   （ブックマークレットの流儀）。& に続く + * - / は ⊕ ⊛ ⊖ ⊘、他の制御文字は U+E000＋コード
  TO_DISP = {
    33 => 0x21D1, 37 => 0x2222, 34 => 0x261E, 95 => 0x2190, 63 => 0x21D2, 126 => 0x003F, 38 => 0x25CB,
    64 => 0x263A, 96 => 0x00AF, 3 => 0x2982, 11 => 0x26BF, 19 => 0x24AE, 21 => 0x00AF, 30 => 0xFF01,
    1 => 0x2264, 26 => 0x2265, 14 => 0x2260
  }
  AMP_OPS = { 43 => 0x2295, 42 => 0x229B, 45 => 0x2296, 47 => 0x2298 }

  #: (Array[Integer]) -> String
  def self.capture_text(bytes)
    cps = []
    i = 0
    n = bytes.size
    while i < n
      b = bytes[i]
      nx = i + 1 < n ? bytes[i + 1] : -1
      if b == 38 && (op = AMP_OPS[nx])
        cps << op; i += 1
      elsif b == 13 then cps << 10
      elsif b == 10 then cps << 0xE00A
      elsif (u = TO_DISP[b]) then cps << u
      elsif b == 0 then nil
      elsif b < 0x20 && b != 9 then cps << 0xE000 + b
      else cps << b
      end
      i += 1
    end
    cps.pack("U*")
  end

  # Smalltalk-76 の文字コード ↔ 表示用の Unicode（docs/st76.md の記号の表。! " & ? @ などは ASCII のまま）。
  #   30 は対話ウインドウの doit の印（LF キーで出る）で、SMALLTALK-72 の流儀にならって ！ にする
  ST76_DISP = {
    1 => 0x2264, 3 => 0x2982, 6 => 0x2261, 7 => 0x25E6, 14 => 0x2260, 15 => 0x21AA, 17 => 0x21D1, 18 => 0x2265,
    19 => 0x24AE, 21 => 0x00AF, 22 => 0x2222, 23 => 0x2299, 27 => 0x21D2, 30 => 0xFF01, 94 => 0x2191, 95 => 0x2190
  }
  ST76_ALTO = {
    0x2264 => 1, 0x2982 => 0o273, 0x2261 => 6, 0x25E6 => 7, 0x2260 => 14, 0x21AA => 15, 0x21D1 => 17, 0x2265 => 18,
    0x24AE => 19, 0x00AF => 21, 0x2222 => 0o37, 0x2299 => 0o335, 0x21D2 => 0o257, 0x2191 => 94, 0x2190 => 95
  }

  # Smalltalk-76 の文字列 → UTF-8（改行 LF）。表にない制御文字は U+E000＋コード
  #: (Array[Integer]) -> String
  def self.st76_text(bytes)
    cps = []
    bytes.each do |b|
      if b == 13 then cps << 10
      elsif (u = ST76_DISP[b]) then cps << u
      elsif b == 0 then nil
      elsif b < 0x20 && b != 9 then cps << 0xE000 + b
      else cps << b
      end
    end
    cps.pack("U*")
  end

  # 貼り付け（Smalltalk-76）: UTF-8 → 打つキーのコード。！ は LF キー（10）、改行は Return（13）。
  #   ⦂ ⇒ ⊙ は Ctrl+; Ctrl+/ Ctrl+] で打つ（0o200 を足したコードは Ctrl＋その字。Ctrl+C は割り込みになる）。
  #   ∢ は Shift+BLANK-TOP（GCHAR の表で 037）
  #: (String) -> Array[Integer]
  def self.st76_codes(text)
    out = []
    bad = 0
    prev_cr = false
    text.each_char do |ch|
      o = ch.ord
      if o == 0xFEFF
        next
      elsif o == 13
        out << 13 unless out.last == 10
      elsif o == 10
        out << 13 unless prev_cr || out.last == 10
      elsif o == 0xFF01
        out << 10
      elsif (c = ST76_ALTO[o])
        out << c
      elsif o >= 0xE000 && o < 0xE020
        out << o - 0xE000
      elsif o < 0x80
        out << o
      else
        out << 126; bad += 1
      end
      prev_cr = o == 13
    end
    $stderr.puts "Paste: #{bad} characters not in the Alto character set were typed as ~" if bad > 0
    out.select { |c| c != 0 && c != 0o24 }
  end

  # SMALLTALK-72 では $ を Ctrl+4 で打つ（kmap で 033 になり、画面に $ が出る。Shift+4 の 044 は別の字）
  #: (Array[Integer]) -> Array[Integer]
  def self.st72_codes(codes)
    codes.map { |c| c == 0o44 ? 0o264 : c }
  end
end

# 文字列を打つ。キーの変化（修飾キーを押す → 字のキーを押す → 離す → 修飾キーを離す）を Alto の
#   待ち行列（Alto#key_change）に積むだけで、出す時機は Alto がフィールドごとに決める（alto.rb の説明）
class Typist
  def initialize(alto)
    @alto = alto
  end

  #: (String) -> void
  def type(str)
    str.each_char { |c| (k = Kbd.for_char(c)) && stroke(k) }
  end

  #: (Array[Integer]) -> void
  def type_codes(codes)
    codes.each { |c| (k = Kbd::BY_CODE[c]) && stroke(k) }
    nil   # codes を返さない（返すと新しい Spinel が、呼び出し側の配列の型の違いを理由にコンパイルを断る）
  end

  #: (Stroke) -> void
  def stroke(k)
    key("LSHIFT", true) if k.shift
    key("CTRL", true) if k.ctrl
    key(k.name, true); key(k.name, false)
    key("CTRL", false) if k.ctrl
    key("LSHIFT", false) if k.shift
  end

  #: (String, bool) -> void
  def key(name, down)
    wm = Kbd::K[name]
    return unless wm
    @alto.key_change(wm[0].to_i, wm[1].to_i, down)
  end

  def idle? = @alto.key_queue_empty?
  def field = nil                      # 互換（時機は Alto の待ち行列が決める）
end
