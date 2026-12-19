# autotype.rb - types a list of steps into the Alto without a window and saves the disk
#
#   ruby autotype.rb DISK OUT STEP...          (CRuby)
#   spinel/autotype DISK OUT STEP...           (compiled with Spinel: sh spinel/build.sh)
#
#   STEP is one of
#     TEXT@N    type TEXT (\r = Return, \n = LF = Down arrow, _ = Left arrow), then run at least N
#               fields, then until the typing is done and the display has stayed on for 300 fields
#     ?NAME@N   run until the file NAME exists on the disk (checked every 2000 fields), then N fields
#     @N        just run N fields as above
#     !mouse X Y@N     move the mouse to X Y (Alto screen coordinates), then as above
#     !buttons B@N     set the mouse buttons to B (4 red, 1 yellow, 2 blue; added; 0 releases all)
#   Boot and the first 300 fields come before the first step. OUT is never overwritten.
#
#   Written in the subset of Ruby that Spinel compiles, so the same file runs under CRuby and, compiled,
#   under Spinel. altorb is deterministic: the same steps give the same disk under both.
require_relative "alto"
require_relative "core_state"
require_relative "alto_typist"

# "\r" and "\n" written as two characters in a step -> the characters themselves
#: (String) -> String
def unescape(s)
  out = String.new
  i = 0
  while i < s.size
    c = s[i].to_s
    if c == "\\" && i + 1 < s.size
      n = s[i + 1].to_s
      if n == "r"
        out << "\r"; i += 2; next
      elsif n == "n"
        out << "\n"; i += 2; next
      end
    end
    out << c
    i += 1
  end
  out
end

# Is there a file NAME (an Alto file name, case ignored) on the disk? Looks for its leader page:
#   a sector whose label says page 0 of a file in use, with the name in the leader (BCPL string at word 6)
#: (DiabloImage, String) -> bool
def file_on_disk?(disk, name)
  want = (name.end_with?(".") ? name : name + ".").downcase
  v = 0
  while v < disk.nsectors
    sec = disk.sector(v)
    lab = sec[1]
    if lab[4].to_i == 0 && lab[0].to_i != 0xFFFF && lab[7].to_i != 0xFFFF
      data = sec[2]
      len = data[6].to_i >> 8
      if len == want.size
        got = String.new
        k = 0
        while k < len
          b = k + 1                                  # byte k+1 of the leader, from word 6
          w = data[6 + b / 2].to_i
          ch = b.even? ? (w >> 8) : (w & 0xFF)
          got << ch.chr
          k += 1
        end
        return true if got.downcase == want
      end
    end
    v += 1
  end
  false
end

if ARGV.size < 2
  $stderr.puts "usage: autotype DISK OUT STEP...   (see the top of autotype.rb)"
  exit 1
end
disk_path = ARGV[0].to_s
out_path = ARGV[1].to_s
steps = ARGV[2, ARGV.size - 2] || []
unless File.exist?(disk_path)
  $stderr.puts "Disk image not found: #{disk_path}"
  exit 1
end
if File.exist?(out_path)
  $stderr.puts "#{out_path} already exists (it is never overwritten)"
  exit 1
end

a = Alto.new(DiabloImage.new(disk_path))
a.enable_xm if a.disk.wants_xm?
ty = Typist.new(a)
a.boot
t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)

# run at least MIN fields, then until typing is done and the display (DASTART, 420) has been on 300 fields
idle = lambda do |min|
  target = a.fields + min
  stable = 0
  cap = a.fields + 60_000
  while !(a.fields >= target && ty.idle? && stable >= 300) && a.fields <= cap
    f0 = a.fields
    a.run(50_000)
    stable = a.mem[0o420].to_i != 0 ? stable + (a.fields - f0) : 0
  end
  a.fields <= cap
end

report = lambda do |n, what|
  el = Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0
  puts "#{n.to_s.rjust(2, "0")} #{what.ljust(44)} field #{a.fields.to_s.ljust(7)} #{el.round(1)}s"
  $stdout.flush
end

ok = idle.call(300)
report.call(1, "(boot)")
n = 1
steps.each do |s|
  n += 1
  at = s.rindex("@")
  if at.nil?
    $stderr.puts "step without @N: #{s}"
    exit 1
  end
  text = unescape(s[0, at].to_s)
  min = s[at + 1, s.size - at - 1].to_s.to_i
  if text.start_with?("!mouse ") || text.start_with?("!buttons ")
    w = text.split(" ")
    if w[0] == "!mouse"
      a.mouse_to(w[1].to_s.to_i, w[2].to_s.to_i)
    else
      a.mouse_buttons = w[1].to_s.to_i
    end
    ok = idle.call(min)
    report.call(n, text)
  elsif text.start_with?("?")
    name = text[1, text.size - 1].to_s
    cap = a.fields + 400_000
    until file_on_disk?(a.disk, name) || a.fields > cap
      f1 = a.fields + 2000
      a.run(50_000) while a.fields < f1
    end
    if a.fields > cap
      $stderr.puts "gave up waiting for #{name}"
      exit 1
    end
    ok = idle.call(min)
    report.call(n, "(until #{name})")
  else
    ty.type(text) unless text.empty?
    ok = idle.call(min)
    report.call(n, text.empty? ? "(wait)" : text.strip[0, 44].to_s)
  end
  puts "   (display off for too long)" unless ok
end
a.disk.save(out_path)
puts "Wrote #{out_path}"
