# run_st72.rb - runs Smalltalk-72 in Ruby alone: reads ALLDEFS into the seed VMEM and does junta
#   ruby run_st72.rb SEED_VMEM ALLDEFS ST8.AL [--headless KEYS PNG]
#     with a window: opens an SDL2 window (on Windows, put SDL2.dll in the same folder)
#       environment variables: SCALE=N window scale; GPU=1 draw with the GPU renderer (default: CPU only)
#     --headless: no window. KEYS are keystrokes (GCHAR codes; \n is LF = do it); the screen is saved as PNG at the end
#   Files: the folder holding ST8.AL is dp0. Smalltalk source files use the .sm extension (as at the time)
#     environment variable ST72_UTF8 = mirror (default): writing a text file also writes a readable UTF-8 copy in utf8/
#                                      replace: write only the UTF-8 copy / off: no conversion
#     A text file written in UTF-8 (with symbols, or with LF-only line ends) is converted to Alto characters
#     when read (except with off)
require_relative "st72_io"
require_relative "vmem_decode2"
include ST72

seed_path, alldefs_path, font_path = ARGV[0, 3]
abort "usage: ruby run_st72.rb VMEM ALLDEFS st8.al [--headless KEYS PNG]" unless font_path
missing = [seed_path, alldefs_path, font_path].reject { |f| File.exist?(f) }
unless missing.empty?
  abort "st72rb: not found: #{missing.join(', ')}\n" \
        "  VMEM, ALLDEFS and st8.al come from animation.dsk (Contralto2). In the altorb folder (the one above\n" \
        "  st72rb), run:  ruby setup/setup.rb\n" \
        "  (or only for st72rb, without making any disk:  ruby setup/setup.rb st72rb)"
end
headless = ARGV[3] == "--headless"
seed = Decoder.new(File.binread(seed_path).unpack("n*")).run
atoms = ST72Reader::AtomTable.new
typed = ST72Reader::ByteSource.new("to filin x (:x. CODE 16)\rfilin \"ALLDEFS\rjunta\r".b)
vm = VM.new(atoms, typed)
vm.files = { "ALLDEFS" => ST72Reader::ByteSource.new(File.binread(alldefs_path)) }
vm.default_font_bytes = File.binread(font_path)
vm.hostdir = File.dirname(File.expand_path(font_path))

conv = {}
cv = lambda do |x|
  case x
  when nil then nil
  when ::Atom then vm.atom(x.hash)
  when Integer then x
  when ::Table
    conv[x.addr] ||= begin
      t = ST72::Tbl.new(x.mask); conv[x.addr] = t
      t.nvars = x.nvars
      x.pairs.each_with_index do |pr, i|
        next if pr.nil?
        fl, at, v = pr
        t.names[i] = at.hash | fl
        t.vals[i] = v.is_a?(Offset) ? v.n : cv.(v)
      end
      t.do_idx = (x.do_slot.addr - x.addr - 5) / 2
      t
    end
  when ::Vector then conv[x.addr] ||= ST72::Vec.new(x.elems.map { |e| cv.(e) })
  end
end
user = cv.(seed.top); user.id = "USER"
sa = seed.state[:SELF]
top = ST72::Arec.new(user)
top.code = cv.(seed.objs[sa.fields[:PC].addr - 1]); top.pc = 0
top.mess = top; top.mode = 2
vm.boot(top)

if headless
  keys = ARGV[4].to_s.gsub("\\n", "\n").split("\\v", -1).flat_map.with_index { |part, i|
    (i.zero? ? [] : [:paste]) + part.bytes.map { |c| c == 10 ? 0o12 : c } }   # \v は貼り付け（環境変数 PASTE のファイル）
  vm.script_keys = keys
  vm.esc_at = ENV["ESCAT"].to_i if ENV["ESCAT"]               # 試験用: その歩数で ESC を押したことにする
  vm.capture_start if ENV["CAPTURE"]                         # 試験用: 写し取りの結果を最後に表示
else
  require_relative "sdl_view"
  vm.setup_screen
  vm.view = SDLView.new(vm.screen, scale: (ENV["SCALE"] || 1).to_i, gpu: ENV["GPU"] == "1")
  vm.view.on_paste = ->(text) { vm.paste_codes(text) }   # Alt+V・Shift+Insert（mac は Cmd+V も）
  vm.view.on_capture = ->(on) { on ? vm.capture_start : vm.capture_stop }   # Alt+C で写し取り開始、Alt+X で終わり
  vm.script_keys = ENV["KEYS"].gsub("\\n", "\n").bytes.map { |c| c == 10 ? 0o12 : c } if ENV["KEYS"]   # 試験用の打鍵
end
begin
  vm.run((ENV["LIMIT"] || Float::INFINITY).to_f)
rescue ST72::Halt => e
  puts "Stopped: #{e.message} (#{vm.steps} steps)"
rescue ST72::STError, NotImplementedError => e
  puts "Error: #{e.class} #{e.message} (#{vm.steps} steps)"
  puts e.backtrace.first(4)
end
vm.screen&.to_png(ARGV[5] || "st72_screen.png") if headless
puts "Captured text:\n#{vm.capture_text}" if headless && ENV["CAPTURE"]
puts "End of the TTY output: #{vm.log[-200..].to_s.inspect}"
puts "Files opened: #{vm.fdata.values.map { |d| [d[:name], d[:bytes].size] }.inspect}" if ENV["SHOWFILES"]
