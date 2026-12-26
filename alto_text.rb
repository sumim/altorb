# alto_text.rb — Alto の Smalltalk-72 文字と Unicode 表示文字の相互変換
#   対応は、sumim が Lively Web 版の Smalltalk-72 でコードを試すときに使っている相互変換ブックマークレットに
#   合わせる（リポジトリの Unicode 化は使わない）。
#   制御文字は U+E000＋コードの私用領域文字として扱う（ブックマークレットの OC/KH/AS/MC/DI と同じ流儀）。
#   ブックマークレットに対応のない制御文字（0x01, 0x0E, 0x0F など）は、私用領域文字のまま残すので往復で失われない。
#   ≤ ≥ ≠（0x01・0x1A・0x0E。Ctrl+A・Ctrl+Z・Ctrl+N）はブックマークレットに無いが、貼り付けで打てるように対応させる。
#   これはファイル（ALLDEFS など）用で、ブックマークレットとは三点だけ違う。どれも往復で元のバイト列に戻すため:
#     ・¯ は 0x15（高位マイナス）に戻す。ブックマークレットは打鍵用なので `（kmap で 025 になる）に戻す
#     ・\ は \ のまま。ブックマークレットは 0x1E に寄せる
#     ・行頭の目印（U+E014）は使わない。0x14 は私用領域文字 U+E014 として普通に扱う
module AltoText
  PUA = ->(c) { (0xE000 + c).chr(Encoding::UTF_8) }

  TO_DISP = {
    "!" => "⇑", "%" => "∢", '"' => "☞", "_" => "←", "?" => "⇒",
    "~" => "?", "&" => "○", "@" => "☺", "`" => "¯",
    PUA[0x03] => "⦂", PUA[0x0B] => "⚿", PUA[0x13] => "⒮",
    PUA[0x15] => "¯", PUA[0x1E] => "！",
    PUA[0x01] => "≤", PUA[0x1A] => "≥", PUA[0x0E] => "≠"
  }.freeze

  TO_ALTO = {
    "⇑" => "!", "∢" => "%", "ᗉ" => "%", "☞" => '"', "←" => "_",
    "⇒" => "?", "?" => "~", "○" => "&", "☺" => "@", "⦂" => PUA[0x03],
    "⚿" => PUA[0x0B], "⒮" => PUA[0x13], "¯" => PUA[0x15], "！" => PUA[0x1E],
    "≤" => PUA[0x01], "≥" => PUA[0x1A], "≠" => PUA[0x0E],
    "⊕" => "&+", "⊛" => "&*", "⊖" => "&-", "⊘" => "&/"
  }.freeze

  OPS = { "+" => "\u2295", "*" => "\u229B", "-" => "\u2296", "/" => "\u2298" }.freeze   # & の重ね打ち
  RE_DISP = Regexp.union(TO_DISP.keys)
  RE_ALTO = Regexp.union(TO_ALTO.keys)

  # Alto のバイト列（制御文字は生のバイト）→ 表示用 Unicode
  def self.to_disp(bytes)
    s = bytes.b.each_char.map { |ch| b = ch.ord; b < 0x20 && ![9, 10, 13].include?(b) ? PUA[b] : b.chr(Encoding::UTF_8) }.join
    s.gsub(/&([+*\/-])/) { OPS[$1] }.gsub(RE_DISP, TO_DISP)
  end

  # 表示用 Unicode → Alto のバイト列
  def self.to_alto(str)
    str.gsub(RE_ALTO, TO_ALTO).each_char.map { |ch| (0xE000...0xE020).cover?(ch.ord) ? (ch.ord - 0xE000).chr : ch.encode("ISO-8859-1") }.join.b
  end

  # ---- ファイル単位の変換（ホストのフォルダで読み書きするテキスト用） ----
  # 読みやすいファイルは UTF-8・改行 LF。Alto の CR（と、Windows で手が入った CRLF）を LF にする。
  # CR を伴わない LF（0x0A）は U+E00A にして残す。CRLF は CR に戻るので、そこだけは往復で元に戻らない。
  def self.to_disp_file(bytes)
    b = bytes.b.gsub("\r\n", "\r").tr("\n", "\x00").tr("\r", "\n")   # NUL を仮置きに使う（テキスト判定で NUL は除外済み）
    to_disp(b).gsub(PUA[0], PUA[0x0A])
  end

  # 読みやすいファイル → Alto のバイト列。改行は CRLF・LF・CR のどれでもよい。
  # Alto の文字にないもの（日本語など）は ~（画面では ?）にし、その文字を unknown に集める。
  def self.from_disp_file(str, unknown = [])
    s = str.dup.force_encoding("UTF-8").sub(/\A\uFEFF/, "").gsub(/\r\n?|\n/, "\r")
    s.gsub(RE_ALTO, TO_ALTO).each_char.map { |ch|
      o = ch.ord
      if (0xE000...0xE020).cover?(o) then (o - 0xE000).chr
      elsif o < 0x80 then ch.b
      else unknown << ch; "~"
      end
    }.join.b
  end

  # Alto のテキストらしいか: 7 ビットで NUL がなく、ほとんどが印字可能な文字か CR・タブ
  def self.alto_text?(bytes)
    b = bytes.b
    return false if b.empty? || b.bytes.any? { |c| c >= 0x80 || c == 0 }
    plain = b.count("\t\r\x20-\x7e")
    plain >= b.size * 0.9 && (b.include?("\r") || !b.include?("\n"))
  end

  # 読みやすい形（UTF-8）で書かれたテキストか: 正しい UTF-8 で NUL がなく、
  # 非 ASCII の文字を含むか、改行が LF だけ（Windows や mac のエディタで書いたもの）
  def self.disp_text?(bytes)
    s = bytes.b.dup.force_encoding("UTF-8")
    return false unless s.valid_encoding? && !s.empty? && !s.include?("\x00")
    !s.ascii_only? || (s.include?("\n") && !s.include?("\r"))
  end
end

if __FILE__ == $0 && ARGV[0] == "--to-alto"        # ruby alto_text.rb --to-alto READABLE.sm OUTPUT
  bad = []
  File.binwrite(ARGV[2] || ARGV[1].sub(/(\.txt)?\z/, ".alto"), AltoText.from_disp_file(File.binread(ARGV[1]), bad))
  warn "Characters not in the Alto character set, written as ~: #{bad.uniq.join(' ')}" unless bad.empty?
elsif __FILE__ == $0
  raw = File.binread(ARGV[0] || "ALLDEFS")
  disp = AltoText.to_disp(raw)
  back = AltoText.to_alto(disp)
  puts "Round trip: #{back == raw ? 'identical' : 'DIFFERENT'}"
  diff = raw.bytes.zip(back.bytes).each_index.select { |i| raw.getbyte(i) != back.getbyte(i) }
  puts "  #{diff.size} differences: " + diff.first(10).map { |i| "#{i}:#{raw.getbyte(i).to_s(16)}->#{back.getbyte(i).to_s(16)}" }.join(" ") unless diff.empty?
  left = disp.each_char.select { |c| (0xE000...0xE020).cover?(c.ord) }.tally
  puts "  Control characters left as private-use characters in the display text: " + left.map { |c, n| format("0x%02X x%d", c.ord - 0xE000, n) }.join(" ")
  File.write((ARGV[0] || "ALLDEFS") + ".disp.txt", disp)
end
