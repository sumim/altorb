# alto_display.rb — Alto の画面（1 ビットのビットマップ）と AL 形式フォント
#
#   AltoBitmap  606×808、1 行 38 語（608 ビット）。語の最上位ビットが左。Alto の表示メモリと同じ並び
#   AlFont      .AL 形式（ST8.AL など）。送り幅とビットマップ（常に 16 ビット幅）を分けて持つ
#               & の ○ のように送り幅より右へはみ出すグリフや、` の下線のような送り幅 0 のグリフも
#               16 ビットを OR で重ねるのでそのまま再現される
#   to_png      窓のない環境で確かめるための PNG 書き出し（zlib だけを使う）
require "zlib"

class AltoBitmap
  WIDTH = 606; HEIGHT = 808; WPL = 38
  attr_reader :words, :width, :height, :wpl

  def initialize(width = WIDTH, height = HEIGHT)
    @width = width; @height = height; @wpl = (width + 15) / 16
    @words = Array.new(@wpl * @height, 0)
  end

  def clear(pattern = 0) = @words.fill(pattern & 0xFFFF)

  def [](x, y)
    return 0 if x < 0 || y < 0 || x >= @width || y >= @height
    (@words[y * @wpl + (x >> 4)] >> (15 - (x & 15))) & 1
  end

  # mode: :or（黒を足す）, :store, :xor, :erase
  def plot(x, y, mode = :or)
    return if x < 0 || y < 0 || x >= @width || y >= @height
    i = y * @wpl + (x >> 4); b = 0x8000 >> (x & 15)
    case mode
    when :or then @words[i] |= b
    when :xor then @words[i] ^= b
    when :erase then @words[i] &= ~b & 0xFFFF
    when :store then @words[i] |= b
    end
  end

  # 16 ビットの行を (x, y) に OR などで重ねる
  def put_row(x, y, bits, mode = :or)
    return if y < 0 || y >= @height || bits.zero?
    16.times { |k| plot(x + k, y, mode) if bits & (0x8000 >> k) != 0 }
  end

  # 行を 1 つの整数として読み書きする（矩形の塗りと移動を速くする）
  def row_bits(y) = @words[y * @wpl, @wpl].inject(0) { |a, w| (a << 16) | w }
  def set_row_bits(y, v)
    (@wpl - 1).downto(0) { |i| @words[y * @wpl + i] = v & 0xFFFF; v >>= 16 }
  end
  def get_bits(x, y, w) = (row_bits(y) >> (@wpl * 16 - x - w)) & ((1 << w) - 1)
  # mode: :store（置き換え）/ :or
  def put_bits(x, y, w, v, mode = :store)
    sh = @wpl * 16 - x - w
    m = ((1 << w) - 1) << sh
    r = row_bits(y)
    r = mode == :or ? (r | ((v << sh) & m)) : ((r & ~m) | ((v << sh) & m))
    set_row_bits(y, r)
  end
  def fill_pattern(x, y, w, h, pattern)
    rowpat = ([pattern & 0xFFFF] * @wpl).inject(0) { |a, p| (a << 16) | p }
    v = (rowpat >> (@wpl * 16 - x - w)) & ((1 << w) - 1)
    (y...(y + h)).each { |yy| put_bits(x, yy, w, v) }
  end

  def fill_rect(x, y, w, h, on = true)
    (y...(y + h)).each { |yy| (x...(x + w)).each { |xx| on ? plot(xx, yy) : plot(xx, yy, :erase) } }
  end

  # 表示用: 1 バイト（8 画素）→ ARGB8888 の 32 バイト、の表で一気に変換する
  def to_argb(fg = [0, 0, 0], bg = [255, 255, 255])
    @lut ||= {}
    lut = (@lut[[fg, bg]] ||= (0..255).map do |byte|
      8.times.map { |k| (byte >> (7 - k)) & 1 == 1 ? [fg[2], fg[1], fg[0], 255] : [bg[2], bg[1], bg[0], 255] }
              .flatten.pack("C*")
    end)
    out = String.new(capacity: @width * @height * 4, encoding: Encoding::BINARY)
    bytes_per_line = @wpl * 2
    full = @width / 8; rem = @width % 8
    @height.times do |y|
      row = @words[y * @wpl, @wpl].pack("n*")
      full.times { |i| out << lut[row.getbyte(i)] }
      out << lut[row.getbyte(full)][0, rem * 4] if rem > 0
    end
    out
  end

  def to_png(path, scale = 1)
    w = @width * scale; h = @height * scale
    raw = String.new(encoding: Encoding::BINARY)
    @height.times do |y|
      line = (0...@width).map { |x| self[x, y] == 1 ? 0 : 255 }
      line = line.flat_map { |v| [v] * scale } if scale > 1
      packed = [0].pack("C") + line.pack("C*")
      scale.times { raw << packed }
    end
    chunk = ->(t, d) { [d.bytesize].pack("N") + t + d + [Zlib.crc32(t + d)].pack("N") }
    png = "\x89PNG\r\n\x1a\n".b + chunk.("IHDR", [w, h, 8, 0, 0, 0, 0].pack("NNCCCCC")) +
          chunk.("IDAT", Zlib::Deflate.deflate(raw)) + chunk.("IEND", "")
    File.binwrite(path, png)
  end
end

class AlFont
  Glyph = Struct.new(:advance, :top, :rows)   # rows: 16 ビットの行（拡張文字は横に連結して複数）
  attr_reader :height, :baseline, :maxwidth

  def initialize(bytes)
    w = bytes.unpack("n*")
    @height = w[0]; @proportional = w[1] >> 15; @baseline = (w[1] >> 8) & 0x7F; @maxwidth = w[1] & 0xFF
    @glyphs = (0..255).map do |c|
      segs = []; idx = c
      8.times do
        xwa = (2 + idx + w[2 + idx]) & 0xFFFF
        xw = w[xwa]; hd = w[xwa + 1]
        top = hd >> 8; xh = hd & 0xFF
        rows = w[xwa - xh, xh]
        if xw & 1 == 1
          segs << [xw >> 1, top, rows]; break
        end
        segs << [16, top, rows]; idx = xw >> 1
      end
      segs
    end
  end

  def self.load(path) = new(File.binread(path))

  def advance(c) = @glyphs[c & 0xFF].sum { |a, _, _| a }

  # (x, y) を文字の左上として描く。戻り値は送り幅
  def draw(bm, c, x, y, mode = :or)
    x0 = x
    @glyphs[c & 0xFF].each do |adv, top, rows|
      rows.each_with_index { |bits, r| bm.put_row(x0, y + top + r, bits, mode) }
      x0 += adv
    end
    advance(c)
  end

  def draw_string(bm, bytes, x, y, mode = :or)
    bytes.each { |c| x += draw(bm, c, x, y, mode) }
    x
  end
end

if __FILE__ == $0
  font = AlFont.load(ARGV[0] || "st8.al")
  bm = AltoBitmap.new
  y = 20
  ["Welcome to SMALLTALK [May 5]".b.bytes,
   "\"x _ 3 &+ 4. !x".b.bytes,
   [0o41, 0o42, 0o44, 0o45, 0o46, 0o53, 0o40, 0o77, 0o100, 0o136, 0o137, 0o176, 0o003, 0o013, 0o023, 0o025, 0o036]].each do |s|
    font.draw_string(bm, s, 20, y); y += font.height + 4
  end
  bm.to_png(ARGV[1] || "display_test.png", 2)
  puts "Wrote #{ARGV[1] || 'display_test.png'}"
end
