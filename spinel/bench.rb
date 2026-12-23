# bench.rb - runs only the Alto core for N instructions, without a window, and measures fields per second
#   (gives identical results under CRuby and Spinel)
#   ruby bench.rb [STATE_FILE] [INSTRUCTIONS] [nohle|hle] [OUT_STATE]   (OUT_STATE: save the state at the end)
require_relative "../alto"
require_relative "../core_state"
path = ARGV[0] || "anim.state"
n = (ARGV[1] || "20000000").to_i
a = Alto.from_core(path)
a.no_hle = true if ARGV[2] == "nohle"
f0 = a.fields
t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
a.run(n)
el = Process.clock_gettime(Process::CLOCK_MONOTONIC) - t
puts "steps=#{a.steps} pc=#{a.pc} fields=#{a.fields - f0} sum=#{a.mem_sum}"
puts format("%.2f s, %.1f fields/s", el, (a.fields - f0) / el)
a.save_core(ARGV[3]) if ARGV.size > 3
