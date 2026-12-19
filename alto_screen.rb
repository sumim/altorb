# alto_screen.rb — Alto の DCB 連鎖とカーソルを、SDL のテクスチャ用の ARGB（606×808）に一気に描く
#   1 バイト（8 画素）ずつ表を引いて詰めるので、画素ごとに描くより桁違いに速い
class Alto
  module Screen
    FG = [0, 0, 0, 255].pack("C*").freeze      # BGRA の順（ARGB8888 のリトルエンディアン）
    BG = [255, 255, 255, 255].pack("C*").freeze
    LUT1 = (0..255).map { |b| (0..7).map { |k| (b >> (7 - k)) & 1 == 1 ? FG : BG }.join.freeze }.freeze
    LUT2 = (0..255).map { |b| (0..7).map { |k| (b >> (7 - k)) & 1 == 1 ? FG * 2 : BG * 2 }.join.freeze }.freeze
    BLANK_LINE = (BG * Alto::DISP_W).freeze
  end

  def render_argb
    w = DISP_W; lb = w * 4
    out = String.new(capacity: lb * DISP_H, encoding: Encoding::BINARY)
    y = 0; d = @mem[DASTART]; guard = 0
    vm = display_mem
    inv_line = Array.new(DISP_H, false)          # その行の帯が白黒反転か（カーソルの色に使う）
    while d != 0 && y < DISP_H && (guard += 1) < 1000
      w1 = @mem[(d + 1) & M]; addr = @mem[(d + 2) & M]; n = @mem[(d + 3) & M] * 2
      low = (w1 & 0x8000) != 0; inv = (w1 & 0x4000) != 0
      htab = (w1 >> 8) & 0o77; nw = w1 & 0xFF
      lut = low ? Screen::LUT2 : Screen::LUT1
      pre = htab * 16 * (low ? 2 : 1)
      n.times do |line|
        break if y >= DISP_H
        inv_line[y] = inv
        if nw.zero?
          out << Screen::BLANK_LINE
        else
          src = (addr + (low ? line / 2 : line) * nw) & M
          row = String.new(capacity: lb, encoding: Encoding::BINARY)
          row << Screen::BG * pre if pre > 0
          nw.times do |k|
            word = vm[(src + k) & M]
            word ^= M if inv
            row << lut[word >> 8] << lut[word & 0xFF]
          end
          if row.bytesize >= lb then out << row.byteslice(0, lb)
          else out << row << Screen::BLANK_LINE.byteslice(0, lb - row.bytesize)
          end
        end
        y += 1
      end
      d = @mem[d]
    end
    out << Screen::BLANK_LINE * (DISP_H - y) if y < DISP_H
    # カーソル（16×16）: 実機（と ContrAlto）と同じく表示のデータに OR する。その行の帯のインクの色
    #   （ふつうの帯なら黒、白黒反転の帯なら白）で描く。XOR ではない
    cx = @mem[CURLOC]; cy = @mem[CURLOC + 1]
    cx -= 0x10000 if cx >= 0x8000; cy -= 0x10000 if cy >= 0x8000
    16.times do |r|
      word = @mem[CURMAP + r]; yy = cy + r
      next if word.zero? || yy < 0 || yy >= DISP_H
      16.times do |b|
        next if (word >> (15 - b)) & 1 == 0
        xx = cx + b
        next if xx < 0 || xx >= w
        o = yy * lb + xx * 4
        ink = inv_line[yy] ? 255 : 0
        3.times { |c| out.setbyte(o + c, ink) }
      end
    end
    out
  end
end
