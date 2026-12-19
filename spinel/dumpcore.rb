# dumpcore.rb - converts a .snap (Marshal format, CRuby only) to a .state (+ .state.dsk), using CRuby
#   ruby dumpcore.rb ../st72shazam.snap anim.state
require_relative "../snap"
require_relative "../core_state"
a = snap_load(ARGV[0], nil)
out = ARGV[1] || ARGV[0].sub(/\.snap\z/, "") + ".state"
a.save_core(out)
puts "Wrote #{out} and #{out}.dsk (at instruction #{a.steps})"
