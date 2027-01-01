# autotype.rb - types a list of steps into the Alto without a window and saves the disk
#
#   ruby autotype.rb DISK OUT STEP...          (CRuby; DISK may be a state file NAME.state: go on from it)
#   spinel/autotype DISK OUT STEP...           (compiled with Spinel: sh spinel/build.sh)
#
#   STEP is one of
#     TEXT@N    type TEXT (\r = Return, \n = LF = Down arrow, \e = ESC, _ = Left arrow), then run at least N
#               fields, then until the typing is done and the display has stayed on for 300 fields
#     ?NAME@N   run until the file NAME exists on the disk (checked every 2000 fields), then N fields
#     @N        just run N fields as above
#     !mouse X Y@N     move the mouse to X Y (Alto screen coordinates), then as above
#     !buttons B@N     set the mouse buttons to B (4 red, 1 yellow, 2 blue; added; 0 releases all)
#     !poke A OLD NEW@0   set the memory word A to NEW (all octal), only if it holds OLD (otherwise stop)
#     !xm@0     (only as the first step) run as an Alto II XM even if the disk does not ask for it
#   Boot and the first 300 fields come before the first step. OUT is never overwritten. When OUT ends in
#   .state, the whole Alto is saved there (with its disk as OUT.dsk), as F12 of altorb.rb does.
#
#   Written in the subset of Ruby that Spinel compiles, so the same file runs under CRuby and, compiled,
#   under Spinel. altorb is deterministic: the same steps give the same disk under both.
require_relative "alto_autotype"

if ARGV.size < 2
  $stderr.puts "usage: autotype DISK OUT STEP...   (see the top of autotype.rb)"
  exit 1
end
err = AutoType.run(ARGV[0].to_s, ARGV[1].to_s, ARGV[2, ARGV.size - 2] || [])
unless err.empty?
  $stderr.puts err
  exit 1
end
