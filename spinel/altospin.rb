# altospin.rb - altorb compiled with Spinel (works like altorb.rb)
#
#   sh build.sh                                    <- compile (see readme.txt)
#   ./altospin [DISK] [options]
#     DISK              a ContrAlto-format disk image (default st72.dsk, made by ruby setup/setup.rb)
#     --state FILE      resume from a state file (.state, made with F12 or dumpcore.rb)
#     --cmd "COMMAND"   a command typed into the Executive after booting; may be repeated
#                       (each later one about 30 million instructions after the previous one). Until the last
#                       one is typed, the window ignores keys and the mouse, and its title asks you to wait
#     --clock-year YEAR    with --state: set the OS clock to now, in the year YEAR (the OS gets the time from the
#                       network, which altospin does not have; Smalltalk-74's clock knows only 1977)
#     --date "mm/dd hhmm"  the date typed at boot (default: now). Only the 1975 OS (st72.dsk, shazam.dsk) asks for
#                       the date, so it is typed only for that OS, unless --date is given
#     --buttons alto    the Alto's button order: left = red, middle = yellow, right = blue
#                       (default: left = red, right = yellow, middle = blue; Alt/Cmd + right click = middle)
#     --scale N         window scale (default 1; resizable, drawn at whole-number scales only)
#     --no-save         do not write disk changes back on exit
#     --full-speed      start at full speed (as fast as this computer runs it) instead of the real
#                       machine's speed (60 fields/s); F11 toggles either way
#     --xm              run as an Alto II XM; needed for Smalltalk-76. Automatic when the disk's OS is newer
#                       than OS 12 (e.g. 18/16, 20/16) or the disk is a Diablo 44
#     --alto1           run as an Alto I even then
#     --3k              give the Alto II XM the 3K control RAM. Automatic when the disk has fillRam.run (Smalltalk-80)
#     --stats           print fields per second (and the renderer used) on exit
#     --gpu             draw with the GPU renderer (default: CPU only, SDL's software renderer)
#     --frames N        stop after N frames (for testing); --ppm FILE writes the last screen as a PPM
#     --testkeys "..."  for testing: from 2 s after start, send one fake key per frame
#                       (scan codes; s:44 means with Shift; 5+4+15 sends several keys in the same frame)
#     --testpaste "..." for testing: paste this text 2 s after start
#
#   Keys and mouse are the same as in altorb.rb (Left arrow = arrow key, Down arrow = LF,
#   F1-F3 blank keys, F4/Caps Lock = LOCK, F5-F9 keyset, Alt+V / Shift+Insert paste,
#   F11 speed toggle, F12 save state).
#   F12 saves alto.state and alto.state.dsk (resume with --state alto.state).
#   Exit: close the window. If the disk was written, the changes go back to DISK
#         (the first time, the original is kept as DISK.bak, and a small window says so).
#         With --no-save, a small window asks whether to write them back after all.
#         When started with only --state, the disk is written to <state name>.dsk
require_relative "../alto"
require_relative "../core_state"
require_relative "../alto_typist"
require_relative "sdl_spin"


# 窓のイベント → Alto のキー・マウス
#   キーの変化は Alto の待ち行列へ（押した順を保ち、SMALLTALK-72 の GCHAR が受け取ってから次を出す。
#   押してすぐ離しても、少なくとも Alto::KEY_HOLD フィールドは押されて見える）
class Input
  attr_reader :quit, :want_snapshot, :want_throttle #: bool
  attr_reader :want_capture #: Integer
  attr_reader :want_disk_save #: bool
  attr_reader :want_save_stamped #: bool
  # busy: 自動入力（日付と --cmd）が残っているあいだは真。押す側のキーとボタン、マウスの移動を受け付けない
  attr_accessor :busy #: bool

  # alto_order: Alto のボタンの並び（左＝赤、中＝黄、右＝青）。偽なら 左＝赤、右＝黄、中＝青（既定）
  def initialize(alto, typist, alto_order)
    @alto = alto; @typist = typist
    @lock = false; @quit = false; @want_snapshot = false; @want_throttle = false; @busy = false
    @want_capture = 0; @want_disk_save = false; @want_save_stamped = false
    # SDL のボタン番号（1 左、2 中、3 右）→ Alto のボタン（4 赤、1 黄、2 青）
    @bmap = alto_order ? [0, 4, 1, 2] : [0, 4, 2, 1]
    @held = [0, 0, 0, 0]                 # 押したときに立てたビット（離すときにそれを下ろす）
  end

  def clear_requests
    @want_snapshot = false; @want_throttle = false; @want_capture = 0; @want_disk_save = false; @want_save_stamped = false
  end

  #: (String, bool) -> void
  def key(name, down) = @typist.key(name, down)

  #: (String) -> void
  def press(k) = key(k, true)

  #: (String) -> void
  def release(k) = key(k, false)

  def tick_keys = nil                  # 互換

  def shift_held? = (@alto.keys[2] & 0x0040) != 0 || (@alto.keys[3] & 0x0008) != 0

  def poll
    loop do
      kind = NV.nv_poll
      break if kind == 0
      a = NV.nv_ev_a; b = NV.nv_ev_b
      case kind
      when 1 then @quit = true
      when 2, 3 then key_event(a, kind == 2, b != 0)
      when 4 then @alto.host_mouse_to(a, b) unless @busy
      when 5 then button_down(a)
      when 6
        if a >= 1 && a <= 3
          @alto.mouse_buttons = @alto.mouse_buttons & ~@held[a]; @held[a] = 0
        end
      when 7                                      # Android の画面の帯: 1 PASTE、2 COPY（写し取りの始め・終わり）
        paste if a == 1 && !@busy
        @want_capture = @alto.capturing? ? 2 : 1 if a == 2
        @want_save_stamped = true if a == 3      # SAVE: 日時を付けた名前で保存（alto-YYYYMMDD-HHMMSS.state）
        @want_throttle = true if a == 4
      when 9                                      # Android の戻るボタン: 終えるか尋ねる
        @quit = true if NV.nv_ask("Quit altorb?\nChanges to the disk are written back.", "Quit", "Cancel", 1) == 0
      when 11 then @quit = true                  # Android の右上のメニュー: Quit・起動し直し（ダイアログで選んだ）
      when 10 then @want_disk_save = true        # Android でアプリが裏に回る: 消されてもよいよう書き戻す
      when 8                                      # Android の画面のキーボード: a = キーの番号、b = 1 押す / 0 離す
        name = NV.nv_kb_name(a)
        if !@busy && name != ""
          @lock = b == 1 if name == "LOCK"
          key(name, b == 1)
        end
      end
    end
  end

  #: (Integer) -> void
  def button_down(sb)
    return if @busy || sb < 1 || sb > 3
    sb = 2 if sb == 3 && NV.nv_alt_gui != 0   # 中ボタンのないマウス向けに、Alt（Mac は Cmd）＋右クリック＝中ボタン
    b = @bmap[sb]
    @held[sb] = b
    @alto.mouse_buttons = @alto.mouse_buttons | b
  end

  #: (Integer, bool, bool) -> void
  def key_event(scan, down, repeat)
    alt = NV.nv_alt_gui != 0
    if down && @busy && scan != Kbd::F11 && scan != Kbd::F12
      return
    elsif Kbd::MODIFIER_SCAN.include?(scan)
      return
    elsif down && ((scan == Kbd::V_SCAN && alt) || (scan == Kbd::INSERT_SCAN && shift_held?))
      paste unless repeat
    elsif down && !repeat && alt && (scan == Kbd::C_SCAN || scan == Kbd::X_SCAN)
      @want_capture = scan == Kbd::C_SCAN ? 1 : 2     # SMALLTALK-72 の写し取り（Alt+C で始め、Alt+X でやめる）
    elsif alt
      return
    elsif scan == Kbd::F12
      @want_snapshot = true if down && !repeat
    elsif scan == Kbd::F11
      @want_throttle = true if down && !repeat
    elsif (bit = Kbd::KEYSET[scan])
      unless repeat
        ks = @alto.keyset
        @alto.keyset = down ? (ks | bit) : (ks & ~bit)
      end
    elsif Kbd::LOCK_SCAN.include?(scan)
      if down && !repeat
        @lock = !@lock; key("LOCK", @lock)
      end
    elsif (k = Kbd::SCAN[scan])
      unless repeat
        down ? press(k) : release(k)
      end
    end
  end

  def paste
    @typist.type_codes(@alto.paste_codes_for(NV.nv_clipboard))
  end
end

class Alto
  # 貼り付ける文字列 → 打つキーのコード（動いているシステムに合わせる）
  #: (String) -> Array[Integer]
  def paste_codes_for(text)
    return Kbd.st76_codes(text) if st76?                  # Smalltalk-76 の記号（↪ ◦ ⇑ など）は別の表
    codes = Kbd.paste_codes(text)
    codes = Kbd.st72_codes(codes) if st72_queue_used >= 0
    codes
  end
  def keyset = @keyset || 0
end

# ---- 引数 ----
disk_arg = nil; state = nil; cmds = []; date = nil; scale = 1; clock_year = 0
alto_order = false
save = true; realtime = true; stats = false; limit = 0; ppm = nil
testkeys = []; testpaste = nil; xm = false; alto1 = false; three_k = false; gpu = 0
args = ARGV.dup
until args.empty?
  x = args.shift
  case x
  when "--state" then state = args.shift
  when "--cmd" then cmds << args.shift.to_s
  when "--date" then date = args.shift
  when "--clock-year" then clock_year = args.shift.to_s.to_i
  when "--buttons"
    v = args.shift.to_s
    if v == "alto" then alto_order = true
    elsif v == "std" then alto_order = false
    else
      $stderr.puts "--buttons takes alto (the Alto's order) or std (the default)"
      exit 1
    end
  when "--scale" then scale = args.shift.to_s.to_i
  when "--no-save" then save = false
  when "--full-speed" then realtime = false
  when "--xm" then xm = true
  when "--alto1" then alto1 = true
  when "--3k" then three_k = true
  when "--gpu" then gpu = 1
  when "--stats" then stats = true
  when "--frames" then limit = args.shift.to_s.to_i
  when "--ppm" then ppm = args.shift
  when "--testkeys" then testkeys = args.shift.to_s.split(" ")
  when "--testpaste" then testpaste = args.shift
  when "-h", "--help"
    File.read(__FILE__).split("\n").each { |l| break unless l.start_with?("#"); puts l }
    exit
  else disk_arg = x
  end
end
scale = 1 if scale < 1
disk_path = if disk_arg then disk_arg.to_s
            elsif state
              st = state.to_s
              (st.end_with?(".state") ? st[0, st.size - 6] : st) + ".dsk"
            else "st72.dsk"
            end

# 無いファイルは、Ruby の例外ではなく何が無いかを言って終わる
missing = lambda do |path, what|
  next false if File.exist?(path)
  $stderr.puts "#{what} not found: #{path}"
  $stderr.puts "  (F12 saves alto.state and alto.state.dsk in the current folder; resume with --state alto.state)" if what.start_with?("State")
  $stderr.puts "  (make it with: ruby setup/setup.rb, in the altorb folder)" if what == "Disk image" && path.end_with?("st72.dsk")
  true
end
if state
  st = state.to_s
  exit 1 if missing.call(st, "State file") || missing.call(st + ".dsk", "State file's disk")
elsif missing.call(disk_path, "Disk image")
  exit 1
end

script_at = []; script_text = []
if state
  a = Alto.from_core(state.to_s)
  a.set_os_clock(clock_year, NV.nv_clock.to_s) if clock_year > 0
  cmds.each_with_index { |c, i| script_at << a.steps + 1_000_000 + i * 30_000_000; script_text << c + "\r" }
else
  a = Alto.new(DiabloImage.new(disk_path))
  if xm || (a.disk.wants_xm? && !alto1)
    a.enable_xm
    if xm
      $stderr.puts "Running as an Alto II XM (--xm)"
    elsif a.disk.os_major >= 13
      $stderr.puts "Running as an Alto II XM (OS #{a.disk.os_major}/#{a.disk.os_minor} on the disk; --alto1 to run as an Alto I)"
    else
      $stderr.puts "Running as an Alto II XM (Diablo 44 disk; --alto1 to run as an Alto I)"
    end
  end
  if three_k || (a.xm? && a.disk.wants_three_k?)
    a.enable_three_k
    $stderr.puts(three_k ? "With the 3K control RAM (--3k)" : "With the 3K control RAM (fillRam.run on the disk)")
  end
  a.boot
  # 日付を聞くのは 1975 年の OS（os_major が 0）だけ。新しい OS には打たない（--date を指定すれば打つ）
  if date || a.disk.os_major == 0
    script_at << 6_000_000; script_text << (date || NV.nv_date).to_s + "\r"
  end
  cmds.each_with_index { |c, i| script_at << 12_000_000 + i * 30_000_000; script_text << c + "\r" }
end
ty = Typist.new(a)
inp = Input.new(a, ty, alto_order)
inp.busy = !script_at.empty?

TITLE = a.xm? ? "altospin - Alto II XM" : "altospin - Smalltalk-72"
exit 1 if NV.nv_open(scale, TITLE, gpu) == 0
set_title = lambda do
  t = realtime ? TITLE + "  - real speed (F11: full speed)" : TITLE
  t += "  - capturing text (Alt+X: stop)" if a.capturing?
  NV.nv_title(inp.busy ? t + "  - typing the startup commands, please wait" : t)
  NV.nv_capturing(a.capturing? ? 1 : 0)
  NV.nv_fullspeed(realtime ? 0 : 1)
end
set_title.call
# 写し取り: dispframe に出た文字を、間を置いて（0.3 秒ごとに）クリップボードへ書く
capture_t = 0.0
capture_flush = lambda do |force|
  if a.capturing? && (force || Process.clock_gettime(Process::CLOCK_MONOTONIC) - capture_t >= 0.3)
    b = a.capture_take
    if b
      NV.nv_set_clipboard(Kbd.capture_text(b)); capture_t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end

now = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
base_t = now.call; base_f = a.fields
last_f = a.fields
frames = 0
stat_t = now.call; stat_f = a.fields

# Alto を少し進めて、フィールドごとの仕事（打鍵）をする
step = lambda do
  a.run(2_000)
  while last_f < a.fields
    last_f += 1
    ty.field
  end
  inp.tick_keys
  while !script_at.empty? && a.steps >= script_at[0]
    ty.type(script_text[0]); script_at.shift; script_text.shift
  end
  if inp.busy && script_at.empty? && ty.idle?   # 最後の文字が Alto に渡ったら、入力を戻す
    inp.busy = false; set_title.call
  end
end

was_busy = inp.busy
begin
  until inp.quit
    if frames >= 60 && !testkeys.empty?
      tk = testkeys.shift.to_s
      sh = tk.start_with?("s:")
      scs = (sh ? tk[2, tk.size - 2].to_s : tk).split("+").map { |x| x.to_i }   # 5+4 = 同じ束で続けて押す
      NV.nv_push_key(225, 1) if sh
      scs.each { |sc| NV.nv_push_key(sc, 1); NV.nv_push_key(sc, 0) }
      NV.nv_push_key(225, 0) if sh
    end
    if frames == 60 && testpaste
      ty.type_codes(a.paste_codes_for(testpaste.to_s))
    end
    inp.poll
    if inp.want_snapshot
      a.save_core("alto.state")
      $stderr.puts "Saved alto.state (at instruction #{a.steps})"
    end
    if inp.want_save_stamped
      sname = "alto-" + NV.nv_stamp + ".state"
      a.save_core(sname)
      $stderr.puts "Saved #{sname} (at instruction #{a.steps})"
      NV.nv_note("Saved " + sname + ".\nThe menu (top right) > Saved states starts from it.")
    end
    if inp.want_throttle
      realtime = !realtime
      base_t = now.call; base_f = a.fields
      set_title.call
    end
    if inp.want_capture == 1 && a.st76?                  # Smalltalk-76: 貼り付け用の文字列を一度だけ写す
      sb = a.st76_scrap
      if sb
        NV.nv_set_clipboard(Kbd.st76_text(sb))
        $stderr.puts "Copied the text last copied or cut in Smalltalk-76 (#{sb.size} characters) to the clipboard"
      else
        $stderr.puts "Smalltalk-76 has no copied text that altospin can read"
        NV.nv_note("Smalltalk-76 has no copied text that can be read.")
      end
    elsif inp.want_capture == 1 && !a.capturing?
      if a.st72_capture_start
        $stderr.puts "Text capture: started. Text shown on the screen is copied to the clipboard (Alt+X: stop)"
      else
        $stderr.puts "Text capture works only in Smalltalk-72, SHAZAM and Smalltalk-76"
        NV.nv_note("Text capture works only in Smalltalk-72, SHAZAM and Smalltalk-76.")
      end
      set_title.call
    elsif inp.want_capture == 2 && a.capturing?
      capture_flush.call(true); a.st72_capture_stop
      $stderr.puts "Text capture: stopped"
      set_title.call
    end
    capture_flush.call(false)
    if inp.want_disk_save && save && a.disk.dirty?
      bak0 = disk_path + ".bak"
      File.binwrite(bak0, File.binread(disk_path)) if File.exist?(disk_path) && !File.exist?(bak0)
      a.disk.save(disk_path)
      $stderr.puts "Wrote the disk changes back to #{disk_path} (the app went to the background)"
    end
    inp.clear_requests
    if was_busy && !inp.busy                    # 自動入力が終わった: 実機の速さの時計をここから数える
      base_t = now.call; base_f = a.fields
    end
    was_busy = inp.busy
    t0 = now.call
    if realtime && !inp.busy                    # 自動入力のあいだは全速（起動の待ちを短く）
      target = base_f + ((t0 - base_t) * 60).floor
      if target - a.fields > 30
        base_t = t0; base_f = a.fields; target = base_f
      end
      step.call while a.fields < target && now.call - t0 < 0.05
      wait = base_t + (a.fields - base_f + 1) / 60.0 - now.call
      NV.nv_delay((([wait, 1 / 60.0].min) * 1000).to_i) if wait > 0
    else
      step.call until now.call - t0 > 0.033
    end
    NV.nv_render(a.mem, a.display_mem)
    NV.nv_present
    frames += 1
    break if limit > 0 && frames >= limit
  end
rescue Alto::Unimpl => e
  $stderr.puts "Unimplemented instruction: #{e.message} (at instruction #{a.steps})"
end

if stats
  el = now.call - stat_t
  $stderr.puts "renderer: #{NV.nv_renderer_name}, #{NV.nv_presented} of #{frames} frames changed and were presented"
  $stderr.puts "#{el.round(1)} s: #{a.fields - stat_f} fields (#{((a.fields - stat_f) / el).round(1)} fields/s), #{frames} frames"
end
NV.nv_ppm(ppm.to_s) if ppm
bak = disk_path + ".bak"
had = File.exist?(disk_path)
write = save
# 窓を閉じて終えたときだけ、小窓で知らせる・尋ねる（--frames で終えたときは出さない）
if a.disk.dirty? && inp.quit
  if !save
    r = NV.nv_ask("The disk has changed. Write the changes back to " + disk_path + "?\n" +
                  "(Started with --no-save; if not written, they are lost.)", "Write back", "Discard", 1)
    write = r == 0
  elsif had && !File.exist?(bak)
    NV.nv_ask("The changes are written back to " + disk_path + ".\n" +
              "This first time, the original is kept as " + bak + ": copy it back to undo.\n" +
              "(Next time, close without writing by starting with --no-save.)", "OK", "", 0)
  end
end
NV.nv_close
if write && a.disk.dirty?
  File.binwrite(bak, File.binread(disk_path)) if had && !File.exist?(bak)
  a.disk.save(disk_path)
  $stderr.puts "Wrote the disk changes back to #{disk_path}" + (had ? " (original kept as #{bak})" : "")
end
