# setupspin.rb - setup without CRuby: makes the disks altorb runs, as setup/setup.rb does, in one program
#   compiled with Spinel. It is the setup of the Android version (the app runs it as another program), and
#   works on a PC as well.
#
#   setupspin ROOT DATA [st72] [shazam] [pygmalion] [st74] [st76] [st80] [--no-tweak]
#
#   ROOT   the folder with animation.dsk, st76boot.dsk, xmsmall.dsk, asprstlk.dsk (what fetch.rb downloads;
#          this program does not download), where the disks are written: st72.dsk, shazam.dsk, pygmalion.dsk,
#          st74.dsk and st74fix.state, xmsmall.dsk44, st80.dsk44
#   DATA   altorb's own files the steps use: DATA/setup/ (BUILD.CM, ABUILD.CM, adisp-fix.diff, shazamfix.sm,
#          shazamtweak.sm, shazammenus.txt, pygenv.txt, pygfactorial.txt), DATA/pygmalion/source/ and
#          DATA/st72samples/*.txt. In this repository DATA is its top folder.
#   With no names it makes each disk whose source disk is in ROOT (pygmalion.dsk is made from st72.dsk). Disks already in ROOT are kept.
#   The steps are setup/make.rb's, the same as setup.rb's: for the same inputs (and SOURCE_DATE_EPOCH) it
#   writes the same bytes. The steps on the Alto run in this program (AutoType.run, alto_autotype.rb).
#   Each line it prints is one step; a line beginning "ERROR: " ends it with that message.
require_relative "../alto_autotype"
require_relative "../setup/make"

# the steps on the Alto, in this program
class InProcessRunner
  #: (String, String, String, Array[String]) -> bool
  def run(title, inp, out, steps)
    err = AutoType.run(inp, out, steps)
    puts "ERROR: #{err}" unless err.empty?
    $stdout.flush
    err.empty?
  end
end

if ARGV.size < 2
  $stderr.puts "usage: setupspin ROOT DATA [st72] [shazam] [pygmalion] [st74] [st76] [st80] [--no-tweak]"
  exit 1
end
root = ARGV[0].to_s
data = ARGV[1].to_s
names = []
tweak = true
i = 2
while i < ARGV.size
  a = ARGV[i].to_s
  if a == "--no-tweak" then tweak = false
  elsif a == "st72" || a == "shazam" || a == "pygmalion" || a == "st74" || a == "st76" || a == "st80" then names << a
  else
    puts "ERROR: unknown: #{a}"
    exit 1
  end
  i += 1
end
has = ->(n) { File.exist?(File.join(root, n)) }
if names.empty?
  names << "st72" << "shazam" << "pygmalion" if has.call("animation.dsk") || has.call("st72.dsk")
  names << "st74" if has.call("st76boot.dsk")
  names << "st76" if has.call("xmsmall.dsk")
  names << "st80" if has.call("asprstlk.dsk")
end
make72 = names.include?("st72") && !has.call("st72.dsk")
make_sz = names.include?("shazam") && !has.call("shazam.dsk")
make_pyg = names.include?("pygmalion") && !has.call("pygmalion.dsk")
make72 = true if make_pyg && !has.call("st72.dsk")    # pygmalion.dsk is made from st72.dsk
make74 = names.include?("st74") && !has.call("st74fix.state") && !has.call("st74.dsk")
make76 = names.include?("st76") && !has.call("xmsmall.dsk44")
make80 = names.include?("st80") && !has.call("st80.dsk44")
need = []
need << "animation.dsk" if (make72 || make_sz) && !has.call("animation.dsk")
need << "st76boot.dsk" if make74 && !has.call("st76boot.dsk")
need << "xmsmall.dsk" if make76 && !has.call("xmsmall.dsk")
need << "asprstlk.dsk" if make80 && !has.call("asprstlk.dsk")
unless need.empty?
  puts "ERROR: not in #{root}: #{need.join(', ')} (fetch.rb downloads them)"
  exit 1
end

samples = []
Dir.glob(File.join(data, "st72samples", "*.txt")).sort.each { |f| samples << [File.basename(f, ".txt"), f] }
epoch = ENV["SOURCE_DATE_EPOCH"].to_s
t = epoch.empty? ? Time.now : Time.at(epoch.to_i).utc
date = t.strftime("%m/%d %H%M")
work = File.join(root, ".setup-work")
Dir.mkdir(work) unless File.directory?(work)
maker = SetupMaker.new(InProcessRunner.new, root, File.join(data, "setup"), samples, work, date)
t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
ok = true
ok = maker.base if ok && (make72 || make_sz)
ok = maker.st72 if ok && make72
ok = maker.shazam(tweak) if ok && make_sz
ok = maker.pygmalion if ok && make_pyg
ok = maker.st74 if ok && make74
ok = maker.st76 if ok && make76
ok = maker.st80 if ok && make80
Dir.glob(File.join(work, "*")).each { |f| File.delete(f) }
Dir.rmdir(work)
unless ok
  puts "ERROR: #{maker.error}"
  exit 1
end
puts "Done (#{(Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0).round} s)"
