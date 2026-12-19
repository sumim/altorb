# st72_reader.rb — CRUTCH.SR の読み取り器（TTRD・RATOM・INTB・READ2/MAKLIS）を Ruby に写したもの
#
#   入力は Alto の生のバイト列（ALLDEFS など）。1 回の read は「括弧の深さ 0 で CR」までを 1 つのリストにする。
#   TTRD（CRUTCH.SR 361 行〜）:
#     (  )      深さを増減して格納。深さが 0 未満になる ) はベルを鳴らして捨てる（REJECT）
#     CR        行末。NUL を置いて RED1 で即座にトークン化。深さ 0 なら read 終了
#     DEL, BS   直前の 1 文字を消す（行頭では無視）。消したのが括弧なら深さを戻す
#     NUL       無視（RDNXT）
#     LF, TAB   エコーするだけで格納しない（RDECO）。つまり区切りにならない
#     \         その read 全体を捨ててやり直す（KILIN）
#     '         次の ' までを読み飛ばす（COMNT）。注記と文字列はリストに残らない
#     その他    格納（1 行 127 文字まで。超えるとベルを鳴らして捨てる）
#   RATOM（488 行〜）:
#     英字で始まり英字・数字（高位マイナス 025 も数字）が続く → 識別子
#     数字（025 を含む）で始まる → 数。先頭が 0 なら 8 進。025 は符号。直後が「.0」なら浮動小数点
#     空白 → 読み飛ばす。それ以外の 1 文字 → 1 文字のアトム
#   INTB: ハッシュ番地から +1 ずつ探し、空きなら印字名の文字列を割り付けて登録
#   READ2/MAKLIS: トークン列の末尾に ) を足し、( ) の入れ子をベクタの入れ子にする
require_relative "st72_hash"

module ST72Reader
  CR = 0o15; LF = 0o12; TAB = 0o11; BS = 0o10; DEL = 0o177; NUL = 0
  LPAR = 0o50; RPAR = 0o51; APOS = 0o47; BSLASH = 0o134; BLANK = 0o40; HIMINUS = 0o25
  MAXCOL = 0o177

  Num   = Struct.new(:value)          # 整数（INTN が小整数か NCLAS かを決める）
  Flt   = Struct.new(:value)          # 「12.0」のような浮動小数点

  # アトム表（ハッシュ番地 → 印字名）。intern の順序が再探索の結果を決めるので順序を保つ
  class AtomTable
    attr_reader :cells, :order
    def initialize(cells = {}) = (@cells = cells.dup; @order = [])
    def intern(name)
      a = ST72Hash.hash(name)
      loop do
        return a if @cells[a] == name
        unless @cells.key?(a)
          @cells[a] = name; @order << a
          return a
        end
        a = (a + 1) & ST72Hash::MXATM
      end
    end
    def name(a) = @cells[a]
  end

  class Reader
    attr_reader :atoms, :log
    # src: 1 文字ずつ返すもの（#getc が整数か nil を返す）。filin 中は TGET がファイルを指す
    def initialize(src, atoms) = (@src = src; @atoms = atoms; @log = [])

    # READC: 1 回分の read。nil は入力の終わり
    def read
      tokens = ttrd
      return nil if tokens.nil?
      maklis(tokens + [@atoms.intern(")")])
    end

    private

    # TTRD: 行ごとにバッファを作り、CR で RED1（トークン化）して溜める
    def ttrd
      catch(:restart) do
        toks = []; buf = []; plev = 1
        loop do
          c = @src.getc
          return nil if c.nil? && buf.empty? && toks.empty?
          c ||= CR                                   # ファイル末尾は行末として扱う
          case c
          when LPAR then plev += 1; stik(buf, c)
          when RPAR
            if plev > 1 then plev -= 1; stik(buf, c) else @log << :bell end
          when CR
            toks.concat(red1(buf)); buf = []
            return toks if plev == 1
          when DEL, BS
            next if buf.empty?
            d = buf.pop
            plev -= 1 if d == LPAR
            plev += 1 if d == RPAR
          when NUL, LF, TAB then next
          when BSLASH then throw :restart, ttrd
          when APOS
            loop { d = @src.getc; break if d.nil? || d == APOS }
          else stik(buf, c)
          end
        end
      end
    end

    def stik(buf, c) = buf.length < MAXCOL ? buf << c : @log << :bell

    # RED1 → RATOM を行末まで
    def red1(buf)
      out = []; i = 0
      while i < buf.length
        c = buf[i]
        if letter?(c)
          j = i; j += 1 while j < buf.length && (letter?(buf[j]) || digit?(buf[j]))
          out << @atoms.intern(buf[i...j].pack("C*")); i = j
        elsif digit?(c)
          i = number(buf, i, out)
        elsif c == BLANK
          i += 1
        else
          out << @atoms.intern(c.chr); i += 1
        end
      end
      out
    end

    def letter?(c) = (0o101..0o132).cover?(c) || (0o141..0o172).cover?(c)
    def digit?(c)  = c == HIMINUS || (0o60..0o71).cover?(c)

    # NUM: 先頭 0 なら 8 進、025 は符号（2 文字目以降の 025 は 025-060 の「数字」として足される＝原典どおり）
    def number(buf, i, out)
      radix = buf[i] == 0o60 ? 8 : 10
      val = 0; sign = false
      if buf[i] == HIMINUS then sign = true else val = buf[i] - 0o60 end
      i += 1
      while i < buf.length && digit?(buf[i])
        val = (val * radix + (buf[i] - 0o60)) & 0xFFFF; i += 1
      end
      val = (-val) & 0xFFFF if sign
      val -= 0x10000 if val >= 0x8000
      if buf[i] == 0o56 && buf[i + 1] == 0o60
        out << Flt.new(val.to_f); return i + 2       # 「.0」まで食べる（FLOAT 経路は 2 文字戻さない）
      end
      out << Num.new(val); i
    end

    # READ2/MAKLIS: 入れ子のベクタ（Ruby の配列。末尾の番兵 NIL は持たない）
    def maklis(toks)
      lp = @atoms.intern("("); rp = @atoms.intern(")")
      stack = [[]]
      toks.each do |t|
        if t == lp then stack << []
        elsif t == rp
          v = stack.pop
          break if stack.empty? && (stack << v)
          stack.last << v
        else stack.last << t
        end
      end
      stack.first.is_a?(Array) && stack.size == 1 ? stack.first : stack.first
    end
  end

  # 文字列からバイトを返すだけの入力
  class ByteSource
    def initialize(bytes) = (@b = bytes.bytes; @i = 0)
    def getc = (c = @b[@i]; @i += 1; c)
    def pos = @i
  end
end

if __FILE__ == $0
  include ST72Reader
  atoms = AtomTable.new
  rd = Reader.new(ByteSource.new(File.binread(ARGV[0] || "ALLDEFS")), atoms)
  forms = []
  while (f = rd.read) do forms << f end
  show = lambda do |x|
    case x
    when Array then "(" + x.map { |e| show.(e) }.join(" ") + ")"
    when Integer then atoms.name(x)
    when Num then x.value.to_s
    when Flt then "#{x.value}"
    end
  end
  puts "reads: #{forms.size}, atoms: #{atoms.cells.size}, bells: #{rd.log.count(:bell)}"
  heads = forms.map { |f| f.first.is_a?(Array) ? "(...)" : show.(f.first) }.tally.sort_by { -_2 }
  puts "First tokens: " + heads.map { |h, n| "#{h} x#{n}" }.join(" ")
  if ARGV[1] == "-v"
    forms.each_with_index { |f, i| s = show.(f); puts "#{i}: #{s[0, 160]}" unless s.start_with?("(to ") }
  end
end
