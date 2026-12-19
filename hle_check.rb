# hle_check.rb - compares each instruction of hle_anim.rb with running the RAM microcode
#   ruby hle_check.rb STATE.snap INSTRUCTIONS
require_relative "snap"; require_relative "hle_anim"
a = snap_load(ARGV[0], nil)
if ENV["KEYS"]
  ty = AltoKbd::Typist.new(a); a.on_field { ty.field }; a.mouse_to(200, 540); ty.type(ENV["KEYS"].gsub('\\n', "\n"))
end
n = (ARGV[1] || 20_000_000).to_i
stat = Hash.new { |h, k| h[k] = [0, 0] }
script = (ENV["SCRIPT"] || "").split(";").map { |x| x.split(":") }   # 例 "1000000:mouse:157:277;2000000:down;3500000:up"
s0 = a.steps
n.times do
  while (sc = script.first) && a.steps - s0 >= sc[0].to_i
    case sc[1]
    when "mouse" then a.mouse_to(sc[2].to_i, sc[3].to_i)
    when "down" then a.mouse_buttons = (sc[2] || 4).to_i
    when "up" then a.mouse_buttons = 0
    end
    script.shift
  end
  ir = a.rd(a.pc)
  if Alto::AnimHLE::TABLE[ir] && stat["%06o" % ir][0] < (ENV["SAMPLES"] || 25).to_i
    x = Marshal.load(Marshal.dump(a.tap { |z| $of = z.instance_variable_get(:@on_field); z.instance_variable_set(:@on_field, nil) })); a.instance_variable_set(:@on_field, $of); x.instance_variable_get(:@uc)&.alto = x
    y = Marshal.load(Marshal.dump(a.tap { |z| z.instance_variable_set(:@on_field, nil) })); a.instance_variable_set(:@on_field, $of); y.instance_variable_get(:@uc)&.alto = y
    ia = a.pc
    x.no_hle = true; x.step          # マイクロコード
    y.pc = (ia + 1) & 0xFFFF; y.anim_hle(ir)
    dm = (0...65536).select { |i| x.mem[i] != y.mem[i] && !(0o400..0o577).include?(i) }
    ok = x.ac == y.ac && dm.empty? && x.carry == y.carry && x.pc == y.pc
    s = stat["%06o" % ir]; s[0] += 1; s[1] += 1 unless ok
    unless ok
      d = dm
      puts "NG %06o pc=%06o ac ucode=#{x.ac.map { |v| v.to_s(8) }} hle=#{y.ac.map { |v| v.to_s(8) }} mem diffs=#{d.size}" % [ir, ia]
      d.first(4).each { |i| puts "   %06o: ucode %06o hle %06o (before %06o)" % [i, x.mem[i], y.mem[i], a.mem[i]] }
    end
  end
  a.step
end
stat.each { |k, (t, ng)| puts "#{k}: #{t} calls, #{ng} mismatches" }
