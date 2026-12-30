# fetch.rb - prepares what altorb needs from Contralto2 (Josh Dersch, https://github.com/jdersch/Contralto2)
#
#   ruby fetch.rb                    the ROMs and the disks
#   ruby fetch.rb rom                only the ROMs        (into ROM/ next to this file)
#   ruby fetch.rb disks              only the disks       (into this folder)
#   ruby fetch.rb animation xmsmall  only these (any of rom, animation, xmsmall, asprstlk, st76boot)
#
#   ROM/            the Alto microcode ROMs. Needed only for microcode loaded with RAMLOAD (e.g. SHAZAM)
#                   and for the Alto II XM (Smalltalk-76); ordinary SMALLTALK-72 runs without them.
#   animation.dsk   the Smalltalk-72 Animation System (Diablo 31)
#   xmsmall.dsk     Smalltalk-76 for the Alto II XM (Diablo 31, OS 18/16)
#   asprstlk.dsk    Smalltalk-80, the February 1981 release, for the Alto II XM with the 3K control RAM
#                   (Diablo 31, OS 19/16). This one comes from Humberto Naves's alto_files
#                   (https://github.com/hsnaves/alto_files, disks/other/fixed: a copy of an archived disk
#                   whose damage he repaired); Diego Gomez Deck pointed us to it.
#   st76boot.dsk    a disk from 1977 that holds Smalltalk-74 (ooze.sv, October 6, 1977; Alto II XM), also from
#                   alto_files (disks/fixed). Diego Gomez Deck and his collaborators found Smalltalk-74 on it.
#
#   Everything comes from one fixed commit of Contralto2 (asprstlk.dsk and st76boot.dsk from one of alto_files) and is
#   checked against the SHA-256 sums below. The ROM and disk contents themselves are Xerox's; Contralto2 distributes them.
#   Existing files are never overwritten: a disk you have used keeps your changes. A ROM file that
#   is already present with the right contents is not downloaded again.
#
#   The disks are used as they come only by setup/setup.rb, which makes from copies of them the disks
#   altorb runs (st72.dsk, shazam.dsk, pygmalion.dsk, st74.dsk, xmsmall.dsk44, st80.dsk44); it runs this
#   script itself when they are missing.
#
#   Without network access: copy the ROM folder of Contralto2 or ContrAlto here (same layout:
#   AltoI/, AltoII/, ACSOURCE.NEW) or set ALTORB_ROM to it, and copy the disks from Contralto2's
#   Contralto/Disks folder.
require "net/http"
require "uri"
require "digest"
require "fileutils"

require_relative "fetch_list"

def get(path, sha, base = RAW)
  uri = URI(base + path)
  res = Net::HTTP.get_response(uri)
  abort "Failed: #{uri} (HTTP #{res.code})" unless res.is_a?(Net::HTTPSuccess)
  data = res.body.b
  abort "Checksum mismatch: #{path} (the file on GitHub is not the expected one)" unless Digest::SHA256.hexdigest(data) == sha
  data
end

args = ARGV.empty? ? ["all"] : ARGV
valid = %w[all rom disks animation xmsmall asprstlk st76boot]
abort "usage: ruby fetch.rb [rom|disks|animation|xmsmall|asprstlk|st76boot ...]" unless args.all? { |a| valid.include?(a) }
want = []
args.each do |a|
  want |= case a
          when "all" then %w[rom animation xmsmall asprstlk st76boot]
          when "disks" then %w[animation xmsmall asprstlk st76boot]
          else [a]
          end
end
here = __dir__
puts "From #{REPO} (commit #{COMMIT[0, 10]}):"

if want.include?("rom")
  dest = File.join(here, "ROM"); got = 0; kept = 0
  ROM_FILES.each do |name, sha|
    path = File.join(dest, name)
    if File.exist?(path) && Digest::SHA256.file(path).hexdigest == sha
      kept += 1; next
    end
    data = get(ROM_DIR + name, sha)
    FileUtils.mkdir_p(File.dirname(path)); File.binwrite(path, data); got += 1
  end
  puts "  ROM/: #{got} downloaded, #{kept} already present (#{ROM_FILES.size} files)"
end

DISKS.each do |name, sha, base|
  next unless want.include?(File.basename(name, ".dsk"))
  path = File.join(here, name)
  if File.exist?(path)
    puts "  #{name}: already here, kept as it is"
  else
    File.binwrite(path, get(name, sha, base))
    puts "  #{name}: downloaded" + (base.include?(REPO) ? "" : " (from hsnaves/alto_files)")
  end
end
puts "Done."
