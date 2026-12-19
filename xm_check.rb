# xm_check.rb - compares the Nova level with the Alto II ROM microcode, one instruction at a time (a debugging aid)
#   ruby xm_check.rb DISK.dsk [INSTRUCTIONS]     prints the first instruction that differs, and the ones before it
#   For each instruction: run it at the Nova level, undo its memory writes and registers, run the same
#   instruction in the ROM microcode from START back to START, and compare the results (ACs, PC, carry,
#   memory writes). Execution continues with the microcode's result
require_relative "alto"
class Alto
  attr_accessor :wlog
  alias wr_plain wr
  def wr(a, v)
    @wlog << [a, @mem[a], v & M] if @wlog && a < 0o177000
    wr_plain(a, v)
  end
end

a = Alto.new(DiabloImage.new(ARGV[0])); a.enable_xm; a.boot
n = (ARGV[1] || "5000000").to_i
uc = a.ucode
hist = []
skipped = Hash.new(0)
n.times do |k|
  ia = a.pc
  ir = a.rd(ia)
  quiet = ((a.steps + 1) & 0x3F) != 0 && !(a.nww != 0 && a.nww < 0x8000)
  special = (ir & 0xE000) == 0x6000 && (ir & 0xFF00) == 0x6200   # 061000-061377（装置まわりの命令は除く）
  unless quiet && !special
    skipped[special ? "%06o" % ir : "tick"] += 1 if special || !quiet
    a.step; next
  end
  pre = [a.ac.dup, a.pc, a.carry, a.nww]
  a.wlog = []
  a.step
  nova = [a.ac.dup, a.pc, a.carry]; nw = a.wlog
  nw.reverse_each { |ad, old, _| a.mem[ad] = old }
  a.ac.replace(pre[0]); a.pc = pre[1]; a.carry = pre[2]; a.nww = pre[3]
  a.wlog = []
  begin
    cycles = uc.run_instruction(:rom, 0o20, stops: [0o20], stop_bank: :rom, limit: 200_000)
  rescue RuntimeError => e
    puts "ROM microcode did not return to START (instruction #{k}, steps=#{a.steps}): #{e.message}"
    puts hist
    puts format("%06o: %06o  ac=%s c%d  <- this instruction", ia, ir, pre[0].map { |v| "%06o" % v }.join(" "), pre[2])
    exit
  end
  mic = [a.ac.dup, a.pc, a.carry]; mw = a.wlog; a.wlog = nil
  hist << format("%06o: %06o  ac=%s c%d", ia, ir, pre[0].map { |v| "%06o" % v }.join(" "), pre[2]); hist.shift if hist.size > 12
  if nova != mic || nw.map { |x| [x[0], x[2]] } != mw.map { |x| [x[0], x[2]] }
    puts "Mismatch (instruction #{k}, steps=#{a.steps})"
    puts hist
    puts "  Nova level: ac=#{nova[0].map { |v| '%06o' % v }.join(' ')} pc=#{'%06o' % nova[1]} c#{nova[2]} writes #{nw.map { |x| '%06o<-%06o' % [x[0], x[2]] }.join(' ')}"
    puts "  ROM       : ac=#{mic[0].map { |v| '%06o' % v }.join(' ')} pc=#{'%06o' % mic[1]} c#{mic[2]} writes #{mw.map { |x| '%06o<-%06o' % [x[0], x[2]] }.join(' ')}"
    exit
  end
end
puts "No mismatch in #{n} instructions. Not compared: #{skipped.inspect}"
