# altorb.rb - a Xerox Alto emulator at the Nova instruction level (SDL2 window): runs the original OS, SMALLTALK-72 and Smalltalk-76
#
#   ruby altorb.rb [DISK] [options]
#     DISK            a ContrAlto-format disk image (.dsk; default st72.dsk, made by ruby setup/setup.rb)
#     --snap FILE     resume from a saved state (.snap, made with F12); skips booting and typing the date
#     --state FILE    resume from a state file (.state; the same format as the Spinel version)
#     --cmd "COMMAND" a command typed into the Executive after booting (e.g. --cmd "RESUME SMALL.SV" / --cmd SMALLTALK)
#                     may be given more than once; each later one is typed about 30 million instructions after
#                     the previous one (to wait for the restart after RAMLOAD). Until the last one is typed,
#                     the window ignores keys and the mouse, and its title asks you to wait
#     --clock-year YEAR  with --state or --snap: set the OS clock to now, in the year YEAR (the OS gets the time
#                     from the network, which altorb does not have; Smalltalk-74's clock knows only 1977)
#     --date "mm/dd hhmm"  the date typed at boot (default: now). Only the 1975 OS (st72.dsk, shazam.dsk) asks for
#                     the date, so it is typed only for that OS, unless --date is given
#     --buttons alto  the Alto's button order: left = red, middle = yellow, right = blue
#     --scale N       window scale (default 1; resizable, drawn at whole-number scales only)
#     --no-save       do not write disk changes back on exit
#     --full-speed    start at full speed (as fast as this computer runs it) instead of the real machine's
#                     speed (60 fields/s); F11 toggles either way
#     --gpu           draw with the GPU renderer (default: CPU only, SDL's software renderer)
#     --xm            run as an Alto II XM (extended memory, Alto II ROMs). Automatic when the disk's OS is newer than
#                     OS 12 (e.g. OS 18/16 or 20/16; Smalltalk-76) or the disk is a Diablo 44 (.dsk44)
#     --alto1         run as an Alto I even then
#     --3k            give the Alto II XM the 3K control RAM (three banks of RAM microcode). Automatic when the
#                     disk has fillRam.run (Smalltalk-80)
#                     e.g. ruby altorb.rb xmsmall.dsk44 --cmd "resume xmsmall.boot"   <- Smalltalk-76
#
#   Keys:  PC keys map to the same positions on the Alto keyboard (Smalltalk reads the keys itself)
#          Left arrow = the Alto arrow key   Down arrow = LF   F1-F3 = the blank keys at the right
#          Caps Lock / F4 = LOCK   F5-F9 = the five-finger keyset
#          Alt+V (Cmd+V on a Mac, or Shift+Insert) = type the clipboard text
#          F12 = save this moment to alto.snap and alto.state (+ alto.state.dsk)
#                (resume with --snap alto.snap or --state alto.state; the Spinel version reads .state too)
#          F11 = toggle between the real machine's speed (60 fields/s) and full speed
#   Mouse: left = red, right = yellow, middle = blue (Alt+right click, or Cmd+right click on a Mac, = middle)
#          --buttons alto gives the Alto's order (left = red, middle = yellow, right = blue)
#   Exit:  close the window. If the disk was written, the changes go back to DISK
#          (the first time, the original is kept as DISK.bak, and a small window says so).
#          With --no-save, a small window asks whether to write them back after all
#          When started with only --snap/--state, the disk in the state is written to <state name>.dsk
#   Files: close the emulator, then use altofs.rb (ls / get / put / rm / mv)
require_relative "alto"
require_relative "alto_screen"
require_relative "snap"
require_relative "core_state"
require_relative "alto_view"

opts = { xm: false, alto1: false, disk: nil, snap: nil, state: nil, cmd: [], date: nil, buttons: :std, scale: 1, save: true, realtime: true }
args = ARGV.dup
until args.empty?
  case (x = args.shift)
  when "--snap" then opts[:snap] = args.shift
  when "--state" then opts[:state] = args.shift
  when "--cmd" then opts[:cmd] << args.shift
  when "--date" then opts[:date] = args.shift
  when "--clock-year" then opts[:clock_year] = args.shift.to_i
  when "--buttons"
    v = args.shift
    abort "--buttons takes alto (the Alto's order) or std (the default)" unless %w[alto std].include?(v)
    opts[:buttons] = v.to_sym
  when "--scale" then opts[:scale] = args.shift.to_i
  when "--no-save" then opts[:save] = false
  when "--full-speed" then opts[:realtime] = false
  when "--xm" then opts[:xm] = true
  when "--alto1" then opts[:alto1] = true
  when "--3k" then opts[:three_k] = true
  when "--gpu" then opts[:gpu] = true
  when "-h", "--help" then puts File.read(__FILE__).lines.take_while { |l| l.start_with?("#") }; exit
  else opts[:disk] = x
  end
end
# 書き戻し先: DISK を指定すればそこ。--snap だけなら、状態の中のディスクを <snap>.dsk に（元の .dsk は触らない）
resume = opts[:snap] || opts[:state]
# 無いファイルは、Ruby の例外ではなく何が無いかを言って終わる
need = lambda do |path, what|
  next if File.exist?(path)
  $stderr.puts "#{what} not found: #{path}"
  $stderr.puts "  (F12 saves alto.snap and alto.state (+ alto.state.dsk) in the current folder)" if what.start_with?("State", "Snapshot")
  exit 1
end
if !resume && !opts[:disk] && !File.exist?("st72.dsk")
  $stderr.puts "st72.dsk not found. Make it (and the other disks) with:  ruby setup/setup.rb"
  $stderr.puts "  or give a disk image: ruby altorb.rb DISK"
  exit 1
end
if opts[:snap] then need.(opts[:snap], "Snapshot")
elsif opts[:state] then need.(opts[:state], "State file"); need.(opts[:state] + ".dsk", "State file's disk")
end
disk_path = opts[:disk] || (resume ? resume.sub(/\.(snap|state)\z/, "") + ".dsk" : "st72.dsk")

if resume
  a = opts[:snap] ? snap_load(opts[:snap], nil) : Alto.from_core(opts[:state])
  a.set_os_clock(opts[:clock_year], Time.now.strftime("%m %d %H %M %S")) if opts[:clock_year]
  script = opts[:cmd].each_with_index.map { |c, i| [a.steps + 1_000_000 + i * 30_000_000, c + "\r"] }
else
  need.(disk_path, "Disk image")
  a = Alto.new(DiabloImage.new(disk_path))
  if opts[:xm] || (a.disk.wants_xm? && !opts[:alto1])    # ディスクの OS の版（または Diablo 44）で決める
    a.enable_xm
    why = a.disk.os_major >= 13 ? "OS #{a.disk.os_major}/#{a.disk.os_minor} on the disk" : "Diablo 44 disk"
    $stderr.puts "Running as an Alto II XM (#{opts[:xm] ? "--xm" : why}; --alto1 to run as an Alto I)"
  end
  if opts[:three_k] || (a.xm? && a.disk.wants_three_k?)  # Smalltalk-80 の fillRam は制御 RAM 3 バンクを使う
    a.enable_three_k
    $stderr.puts "With the 3K control RAM (#{opts[:three_k] ? "--3k" : "fillRam.run on the disk"})"
  end
  a.boot
  # 日付を聞くのは 1975 年の OS（版の語がない、os_major が 0）だけ。新しい OS には打たない（--date を指定すれば打つ）
  script = []
  script << [6_000_000, (opts[:date] || Time.now.strftime("%m/%d %H%M")) + "\r"] if opts[:date] || a.disk.os_major == 0
  opts[:cmd].each_with_index { |c, i| script << [12_000_000 + i * 30_000_000, c + "\r"] }
end
ty = AltoKbd::Typist.new(a); a.on_field { ty.field }

view = AltoView.new(a, ty, scale: opts[:scale], gpu: opts[:gpu], buttons: opts[:buttons])
view.on_snapshot = lambda do
  snap_save(a, "alto.snap"); a.save_core("alto.state")
  warn "Saved alto.snap and alto.state (at instruction #{a.steps})"
end

TITLE = a.xm? ? "altorb - Alto II XM" : "altorb - Smalltalk-72"
now = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
realtime = opts[:realtime]
base_t = now.(); base_f = a.fields
# 自動入力（日付と --cmd）が残っているあいだは、キーとマウスを受け付けず、題にそう出す
set_title = lambda do
  t = realtime ? "#{TITLE}  - real speed (F11: full speed)" : TITLE
  t += "  - capturing text (Alt+X: stop)" if a.capturing?
  view.title = view.busy ? "#{t}  - typing the startup commands, please wait" : t
end
# 写し取り: dispframe に出た文字を、間を置いて（0.3 秒ごとに）クリップボードへ書く
capture_t = 0.0
capture_flush = lambda do |force|
  next unless a.capturing?
  next if !force && Process.clock_gettime(Process::CLOCK_MONOTONIC) - capture_t < 0.3
  if (b = a.capture_take)
    view.set_clipboard(Kbd.capture_text(b)); capture_t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
view.on_capture = lambda do |on|
  if on && a.st76?                                       # Smalltalk-76: 貼り付け用の文字列を一度だけ写す（Alt+X は何もしない）
    if (b = a.st76_scrap)
      view.set_clipboard(Kbd.st76_text(b))
      warn "Copied the text last copied or cut in Smalltalk-76 (#{b.size} characters) to the clipboard"
    else warn "Smalltalk-76 has no copied text that altorb can read"
    end
  elsif on && !a.capturing?
    if a.st72_capture_start then warn "Text capture: started. Text shown on the screen is copied to the clipboard (Alt+X: stop)"
    else warn "Text capture works only in Smalltalk-72, SHAZAM and Smalltalk-76"
    end
  elsif !on && a.capturing?
    capture_flush.(true); a.st72_capture_stop
    warn "Text capture: stopped"
  end
  set_title.()
end
view.busy = !script.empty?
set_title.()
view.on_throttle = lambda do
  realtime = !realtime
  base_t = now.(); base_f = a.fields
  set_title.()
end
feed = lambda do
  view.tick_keys
  while (s = script.first) && a.steps >= s[0]; ty.type(s[1]); script.shift; end
  if view.busy && script.empty? && ty.idle?          # 最後の文字が Alto に渡ったら、入力を戻す
    view.busy = false; set_title.()
  end
end

frames = 0; limit = (ENV["FRAMES"] || 0).to_i
stat0 = [now.(), a.fields]
was_busy = view.busy
begin
  until view.quit?
    view.poll
    if was_busy && !view.busy                   # 自動入力が終わった: 実機の速さの時計をここから数える
      base_t = now.(); base_f = a.fields
    end
    was_busy = view.busy
    t0 = now.()
    if realtime && !view.busy                   # 自動入力のあいだは全速（起動の待ちを短く）
      # 実機の速さ: 経った時間 × 60 フィールドまで進め、先に進みすぎたら待つ
      target = base_f + ((t0 - base_t) * 60).floor
      if target - a.fields > 30                 # 追いつけないほど遅れたら、そこから数え直す
        base_t = t0; base_f = a.fields; target = base_f
      end
      while a.fields < target && now.() - t0 < 0.05
        a.run(2_000); feed.()
      end
      wait = base_t + (a.fields - base_f + 1) / 60.0 - now.()
      sleep([wait, 1 / 60.0].min) if wait > 0
    else
      loop do
        a.run(20_000); feed.()
        break if now.() - t0 > 0.033
      end
    end
    capture_flush.(false)
    view.present
    frames += 1
    break if limit > 0 && frames >= limit
  end
rescue Alto::Unimpl => e
  warn "Unimplemented instruction: #{e.message} (at instruction #{a.steps}, pc=#{a.pc.to_s(8)})"
ensure
  if ENV["NOVA_STATS"]
    el = now.() - stat0[0]
    $stderr.puts "renderer: #{view.renderer_name}, #{view.presented} of #{frames} frames changed and were presented"
    $stderr.puts format("%.1f s: %d fields (%.1f fields/s), %d frames", el, a.fields - stat0[1], (a.fields - stat0[1]) / el, frames)
  end
  if ENV["PNG"]
    bm = AltoBitmap.new(Alto::DISP_W, Alto::DISP_H); a.render(bm); bm.to_png(ENV["PNG"])
  end
  bak = disk_path + ".bak"
  had = File.exist?(disk_path)
  write = opts[:save]
  # 窓を閉じて終えたときだけ、小窓で知らせる・尋ねる（FRAMES などで終えたときは出さない）
  if a.disk.dirty? && view.quit?
    if !opts[:save]
      r = view.ask("altorb", "The disk has changed. Write the changes back to #{disk_path}?\n" \
                   "(Started with --no-save; if not written, they are lost.)", ["Write back", "Discard"], default: 1)
      write = r == 0
    elsif had && !File.exist?(bak)
      view.ask("altorb", "The changes are written back to #{disk_path}.\n" \
               "This first time, the original is kept as #{bak}: copy it back to undo.\n" \
               "(Next time, close without writing by starting with --no-save.)", ["OK"])
    end
  end
  view.close
  if write && a.disk.dirty?
    File.binwrite(bak, File.binread(disk_path)) if had && !File.exist?(bak)
    a.disk.save(disk_path)
    warn "Wrote the disk changes back to #{disk_path}" + (had ? " (original kept as #{bak})" : "")
  end
end
