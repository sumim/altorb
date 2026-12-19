# alto_kbd.rb — Alto のキーボード: キーの位置（177034+語, ビット）と、文字を打つための対応
#   位置は Contralto2 の Keyboard.cs と同じ。押すとビットが立つ（読むときに Alto が反転して 0 になる）。
require_relative "alto_typist"

module AltoKbd
  K = {
    "5" => [0, 0x8000], "4" => [0, 0x4000], "6" => [0, 0x2000], "e" => [0, 0x1000], "7" => [0, 0x0800],
    "d" => [0, 0x0400], "u" => [0, 0x0200], "v" => [0, 0x0100], "0" => [0, 0x0080], "k" => [0, 0x0040],
    "-" => [0, 0x0020], "p" => [0, 0x0010], "/" => [0, 0x0008], "\\" => [0, 0x0004], :lf => [0, 0x0002],
    :bs => [0, 0x0001],
    "3" => [1, 0x8000], "2" => [1, 0x4000], "w" => [1, 0x2000], "q" => [1, 0x1000], "s" => [1, 0x0800],
    "a" => [1, 0x0400], "9" => [1, 0x0200], "i" => [1, 0x0100], "x" => [1, 0x0080], "o" => [1, 0x0040],
    "l" => [1, 0x0020], "," => [1, 0x0010], "'" => [1, 0x0008], "]" => [1, 0x0004], :blank_middle => [1, 0x0002],
    :blank_top => [1, 0x0001],
    "1" => [2, 0x8000], :esc => [2, 0x4000], :tab => [2, 0x2000], "f" => [2, 0x1000], :ctrl => [2, 0x0800],
    "c" => [2, 0x0400], "j" => [2, 0x0200], "b" => [2, 0x0100], "z" => [2, 0x0080], :lshift => [2, 0x0040],
    "." => [2, 0x0020], ";" => [2, 0x0010], :return => [2, 0x0008], :arrow => [2, 0x0004], :del => [2, 0x0002],
    "r" => [3, 0x8000], "t" => [3, 0x4000], "g" => [3, 0x2000], "y" => [3, 0x1000], "h" => [3, 0x0800],
    "8" => [3, 0x0400], "n" => [3, 0x0200], "m" => [3, 0x0100], :lock => [3, 0x0080], " " => [3, 0x0040],
    "[" => [3, 0x0020], "=" => [3, 0x0010], :rshift => [3, 0x0008], :blank_bottom => [3, 0x0004]
  }.freeze

  # ASCII の文字 → [キー, Shift か]（Alto のキーボードの刻印どおり）
  SHIFTED = { "!" => "1", "@" => "2", "#" => "3", "$" => "4", "%" => "5", "~" => "6", "&" => "7", "*" => "8",
              "(" => "9", ")" => "0", "`" => "-", "+" => "=", "{" => "[", "}" => "]", ":" => ";", '"' => "'",
              "<" => ",", ">" => ".", "?" => "/", "|" => "\\" }.freeze

  def self.for_char(ch)
    case ch
    when "\r" then [:return, false]
    when "\n" then [:lf, false]
    when "\b" then [:bs, false]
    when "\e" then [:esc, false]
    when "\t" then [:tab, false]
    when "\x7f" then [:del, false]
    when "_" then [:arrow, false]          # ← は矢印キー（Shift+- は SMALLTALK では 0140 の別の字になる）
    when "^" then [:arrow, true]           # ↑ は Shift+矢印キー
    when /[a-z0-9\-\/\\,'\]\[.;= ]/ then [ch, false]
    when /[A-Z]/ then [ch.downcase, true]
    else SHIFTED[ch] ? [SHIFTED[ch], true] : nil
    end
  end

  # 文字列を打つ Typist は alto_typist.rb のもの（altospin・autotype と共用。Spinel でもコンパイルできる）
  Typist = ::Typist
end
