# st72text.rb - converts Smalltalk-72 text between the PC (UTF-8, with the symbols as they look on the
#   screen) and the Alto (the character codes of the 1975 Smalltalk-72)
#
#   ruby st72text.rb toalto IN OUT       PC text -> Alto file (then: ruby altofs.rb st72.dsk put OUT NAME)
#   ruby st72text.rb topc IN OUT         Alto file (from altofs.rb get) -> PC text
#
# On the PC side the symbols are written as they appear in the manual and on the screen:
#   ☞ ← ⇒ ⇑ ∢ ○ ☺ ≤ ≥ ≠ ⦂ ⚿ ⒮ ¯ ? and ！ (a full-width ! is the doit, LF; at the end of a line it ends
#   an expression the way typing the Down arrow does). Lines end with CR on the Alto.
#   The integer operators ○+ ○* ○- ○/ (or, and, exclusive or, shift) may be written ⊕ ⊛ ⊖ ⊘, as the
#   paste (Alt+V) and alto_text.rb do; topc writes them that way.
#   $ is the dollar sign of Smalltalk-72 (033, typed with Ctrl+4); the character 044 (Shift+4) is another
#   glyph and is written \x24 by topc. Other control characters may be written as U+E000 + the code
#   (U+E006 is the @ that Ctrl+2 types).
# The ASCII characters that the Alto shows as symbols (" _ ? ! % & @ ~ and some control codes) cannot be
# written as themselves; ? is the question mark and becomes ~ on the Alto. Anything else outside ASCII
# is refused, so that a file never changes silently.

module ST72Text
  TO_ALTO = {
    "☞" => '"', "←" => "_", "⇒" => "?", "⇑" => "!", "∢" => "%", "○" => "&", "☺" => "@",
    "≤" => "\x01", "≥" => "\x1a", "≠" => "\x0e", "⦂" => "\x03", "⚿" => "\x0b", "⒮" => "\x13",
    "¯" => "\x15", "?" => "~", "！" => "\n", "\n" => "\r", "\t" => "\t", "$" => "\x1b",
    "⊕" => "&+", "⊛" => "&*", "⊖" => "&-", "⊘" => "&/"
  }.freeze
  TO_PC = TO_ALTO.reject { |_, v| v.size > 1 }.invert.freeze
  OPS_PC = { "+" => "⊕", "*" => "⊛", "-" => "⊖", "/" => "⊘" }.freeze
  AMBIGUOUS = '"_!%&@~'
  class Error < StandardError; end

  # PC text (UTF-8) -> Alto bytes; NAME is used in messages
  def self.to_alto(text, name = "text")
    text = text.dup.force_encoding("UTF-8").sub(/\A\uFEFF/, "").gsub("\r\n", "\n")
    bytes = +""
    text.each_line.with_index(1) do |line, n|
      line.each_char do |c|
        if TO_ALTO.key?(c) then bytes << TO_ALTO[c]
        elsif c.ord.between?(0xE000, 0xE01F) then bytes << (c.ord - 0xE000).chr
        elsif AMBIGUOUS.include?(c) then raise Error, "#{name}:#{n}: '#{c}' shows as a symbol on the Alto; write the symbol instead"
        elsif c.ord.between?(32, 126) then bytes << c
        else raise Error, "#{name}:#{n}: no Alto character for #{c.inspect}"
        end
      end
    end
    bytes.b
  end

  # Alto bytes -> PC text
  def self.to_pc(bytes)
    text = +""
    bs = bytes.bytes
    i = 0
    while i < bs.size
      c = bs[i].chr
      if c == "&" && (op = OPS_PC[bs[i + 1]&.chr])
        text << op; i += 2; next
      end
      text << (TO_PC[c] || (bs[i].between?(32, 126) && c != "$" ? c : format("\\x%02x", bs[i])))
      i += 1
    end
    text
  end
end

if $0 == __FILE__
  mode, inp, out = ARGV
  abort("usage: ruby st72text.rb toalto|topc IN OUT") unless %w[toalto topc].include?(mode) && inp && out
  abort("st72text: #{out} exists (it is never overwritten)") if File.exist?(out)
  begin
    if mode == "toalto"
      File.binwrite(out, ST72Text.to_alto(File.read(inp, encoding: "UTF-8"), inp))
    else
      File.write(out, ST72Text.to_pc(File.binread(inp)))
    end
  rescue ST72Text::Error => e
    abort("st72text: #{e.message}")
  end
end
