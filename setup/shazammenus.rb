# shazammenus.rb - makes the Smalltalk-72 SHAZAM menu picture file from shazammenus.txt
#
#   ruby shazammenus.rb [INPUT] [OUTPUT]          (default: shazammenus.txt -> shazammenus)
#   ruby shazammenus.rb [INPUT] [OUTPUT] --verify REFERENCE
#
# No emulator is needed. Menu geometry follows mkmenus3.py; masks are explicit in the input.
# Compression follows AUTIL.SR (CDSUB, HDSTARTC, BDCLEARC, RESETC) and AMISC.SR (BDHDR), from animation.dsk.
# For the supplied menu definitions, the output is byte-identical to the Alto-generated file.
# (The Ruby version of shazammenus.py; it writes the same bytes.)
require "digest"

module ShazamMenus
  class Error < StandardError; end

  TONEW = { 15 => -1, 17 => -1286, 19 => -23131, 20 => 1025, 21 => 1285 }.freeze
  BUTTON = { 1 => "movepic", 2 => "draw", 3 => "sleep", 4 => "move", 5 => "singstep", 6 => "select",
             7 => "movewindow", 8 => "copy", 9 => "changewindow", 10 => "crossvis", 11 => "erasecel",
             12 => "brushselect", 13 => "toneselect", 14 => "play", 18 => "T", 22 => "brush1",
             23 => "brush2", 24 => "brush3", 25 => "brush4", 26 => "brush11" }.freeze
  STRIP_CODES = [22, 23, 24, 25, 26, 18].freeze
  # picture number, rows, row height, columns, column width, buttons
  MENUS = [[6, 3, 12, 3, 12, [1, 10, 3, 12, 2, 13, 7, 11, 9]],
           [7, 3, 12, 3, 12, [1, 4, 3, 5, 6, 14, 7, 8, 9]],
           [8, 3, 12, 3, 12, [15, 16, 17, 16, 18, 16, 19, 20, 21]],
           [9, 2, 12, 2, 12, [22, 23, 24, 25]],
           [10, 12, 10, 12, 10, [22, 23, 24, 25, 26, 15, 16, 17, 18, 19, 20, 21]]].freeze

  # read the explicit three-color icons, keeping all interior spaces
  def self.read_icons(path)
    expected = {}
    BUTTON.each { |code, name| expected[name] = 12 unless code == 26 }
    STRIP_CODES.each { |code| expected["strip_" + BUTTON[code]] = 10 }
    art = {}
    current = nil
    numbers = {}
    text = File.read(path, encoding: "UTF-8").delete_prefix("\uFEFF")   # (Spinel reads only UTF-8 or BINARY)
    text.split(/\r?\n/).each_with_index do |line, k|
      lineno = k + 1
      next if line.strip.empty? || line.start_with?("#")
      if line.start_with?("==")
        f = line.split
        unless f.size == 3 && f[0] == "==" && f[1].match?(/\A[0-9]+\z/)
          raise Error, "line #{lineno}: expected == NUMBER NAME"
        end
        number = f[1].to_i
        current = f[2]
        raise Error, "line #{lineno}: duplicate icon number or name" if numbers[number] || art.key?(current)
        raise Error, "line #{lineno}: unknown icon #{current}" unless expected.key?(current)
        numbers[number] = true
        art[current] = []
      else
        raise Error, "line #{lineno}: pixel row before icon header" if current.nil?
        size = expected[current]
        unless line.size == size + 2 && line.start_with?("|") && line.end_with?("|")
          raise Error, "line #{lineno}: #{current}: expected #{size} pixels between bars"
        end
        row = line[1..-2]
        raise Error, "line #{lineno}: invalid pixel character in #{current}" unless row.match?(/\A[# .]*\z/)
        art[current] << row
        raise Error, "line #{lineno}: too many rows in #{current}" if art[current].size > size
      end
    end
    expected.each { |name, size| raise Error, "#{name}: expected #{size} rows" unless art[name]&.size == size }
    art
  end

  def self.tone_rows(word, w, h)
    v = word & 0xFFFF
    nib = [(v >> 12) & 15, (v >> 8) & 15, (v >> 4) & 15, v & 15]
    (0...h).map { |y| (0...w).map { |x| ((nib[y % 4] >> (3 - x % 4)) & 1) == 1 ? "#" : " " }.join }
  end

  # a complete cell, with no cropping or automatic masking
  def self.cell_art(art, code, cw, rh, strip)
    if TONEW.key?(code) || code == 16
      return tone_rows(TONEW.fetch(code, 0), cw, rh) if strip
      return ["." * cw] + tone_rows(TONEW.fetch(code, 0), cw - 2, rh - 2).map { |r| "." + r + "." } + ["." * cw]
    end
    art[(strip ? "strip_" : "") + BUTTON[code]]
  end

  # {[x, y] => char}, using the same geometry as the hit test in shazam.sm
  def self.picture(art, rows, rw, cols, cw, buttons, strip)
    d = {}
    buttons.each_with_index do |code, k|
      r = k / cols + 1
      c = k % cols + 1
      x0 = -cols * cw / 2 + cw * (c - 1)
      ytop = rows * rw / 2 - rw * (r - 1) - (strip ? 1 : 0)   # strip: 1 dot lower so the frame's top line shows
      cell_art(art, code, cw, rw, strip).each_with_index do |line, iy|
        line.each_char.with_index { |ch, ix| d[[x0 + ix, ytop - iy]] = ch unless ch == "." }
      end
    end
    if strip                                     # 1-dot black line under the band
      yb = rows * rw / 2 - rw - 1
      ((-cols * cw / 2 + 1)...(cols * cw / 2 - 1)).each { |x| d[[x, yb]] = "#" }
    end
    d
  end

  # AUTIL.SR CDSUB: two 16-bit bitplanes, EXT and PIC. White (0,0), transparent (1,0), black (1,1).
  def self.compress_tile(d, x, y)
    ext = pic = 0
    4.times do |dy|
      4.times do |dx|
        c = d.fetch([x + dx, y - dy], ".")
        ext = (ext << 1) | (c != " " ? 1 : 0)
        pic = (pic << 1) | (c == "#" ? 1 : 0)
      end
    end
    if pic == 0
      return [11, []] if ext == 0xFFFF            # transparent
      return [2, []] if ext == 0                  # white
      return [13, [ext]]                          # no black
    end
    return [1, []] if pic == 0xFFFF               # black
    if ext == pic
      return [3, []] if pic == 0xA5A5             # GREY3 (octal 122645)
      return [12, [pic]]                          # opaque
    end
    return [14, [pic]] if ext == 0xFFFF           # no white
    [15, [ext, pic]]                              # mixed
  end

  def self.compress_box(d, x, y)
    tiles = []
    4.times { |j| 4.times { |i| tiles << compress_tile(d, x + 4 * i, y - 4 * j) } }
    header = []
    # HDSTARTC uses ADDS (add and byte swap): four successive tile codes a,b,c,d become nibbles c,a,d,b.
    (0...16).step(4) do |i|
      a, b, c, e = tiles[i, 4].map(&:first)
      header << ((c << 12) | (a << 8) | (e << 4) | b)
    end
    header + tiles.flat_map(&:last)
  end

  def self.encode_picture(pic, d)
    # BINIT's board starts at (-120,136). Each box is 16x16; its top-left corner is congruent to (8,8).
    # mkmenus3 paints top to bottom, left to right; AUTIL allocates boxes downward in memory and then
    # compresses in ascending address order: the reverse of the first-touch order.
    keys = d.keys.sort_by { |x, y| [-y, x] }.map { |x, y| [8 + (x - 8) / 16 * 16, 8 + (y - 8 + 15) / 16 * 16] }.uniq
    raise Error, "picture #{pic} has no visible pixels" if keys.empty?
    if d.keys.any? { |x, y| !(x >= -120 && x < 136 && y > -120 && y <= 136) }
      raise Error, "picture #{pic} exceeds the easel bounds"
    end
    xmin = keys.map(&:first).min
    xmax = keys.map(&:first).max + 16
    ymin = keys.map(&:last).min - 16
    ymax = keys.map(&:last).max
    width = (xmax - xmin) / 16
    height = (ymax - ymin) / 16
    # PLEN, PICNO, DADDR, SPARE, PXMIN, PXMAX, PYMIN, PYMAX, PWIDE, PDISP
    words = [0, pic, 0, 0, xmin / 4, xmax / 4, ymin / 4, ymax / 4, width, 0] + [0] * (width * height)
    keys.reverse_each do |x, y|
      i = 10 + (ymax - y) / 16 * width + (x - xmin) / 16
      words[i] = 128 + words.size - i
      words.concat(compress_box(d, x, y))
    end
    words[0] = words.size
    words.map { |w| w & 0xFFFF }.pack("n*")
  end

  def self.generate(art)
    MENUS.map { |pic, rows, rw, cols, cw, buttons| encode_picture(pic, picture(art, rows, rw, cols, cw, buttons, pic == 10)) }.join.b
  end
end

if $PROGRAM_NAME == __FILE__
  args = ARGV.dup
  verify = nil
  if (i = args.index("--verify"))
    verify = args[i + 1] or abort "usage: --verify REFERENCE"
    args.slice!(i, 2)
  end
  input = args[0] || "shazammenus.txt"
  output = args[1] || "shazammenus"
  begin
    raise ShazamMenus::Error, "output must not overwrite the input file" if File.expand_path(input) == File.expand_path(output)
    data = ShazamMenus.generate(ShazamMenus.read_icons(input))
    if verify
      ref = File.binread(verify)
      if data != ref
        off = (0...[data.bytesize, ref.bytesize].min).find { |k| data.getbyte(k) != ref.getbyte(k) } || [data.bytesize, ref.bytesize].min
        raise ShazamMenus::Error, "reference differs at byte #{off} (generated #{data.bytesize}, reference #{ref.bytesize} bytes)"
      end
      puts "Verified: identical to #{verify}"
    end
    File.binwrite(output, data)
  rescue ShazamMenus::Error, SystemCallError => e
    abort "Error: #{e.message}"
  end
  puts "#{output}: #{data.bytesize} bytes"
  puts "SHA-256: #{Digest::SHA256.hexdigest(data)}"
end
