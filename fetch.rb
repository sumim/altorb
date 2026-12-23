# fetch.rb - prepares what altorb needs from Contralto2 (Josh Dersch, https://github.com/jdersch/Contralto2)
#
#   ruby fetch.rb                    the ROMs and the disks
#   ruby fetch.rb rom                only the ROMs        (into ROM/ next to this file)
#   ruby fetch.rb disks              only the disks       (into this folder)
#   ruby fetch.rb animation xmsmall  only these (any of rom, animation, xmsmall, asprstlk)
#
#   ROM/            the Alto microcode ROMs. Needed only for microcode loaded with RAMLOAD (e.g. SHAZAM)
#                   and for the Alto II XM (Smalltalk-76); ordinary SMALLTALK-72 runs without them.
#   animation.dsk   the Smalltalk-72 Animation System (Diablo 31)
#   xmsmall.dsk     Smalltalk-76 for the Alto II XM (Diablo 31, OS 18/16)
#   asprstlk.dsk    Smalltalk-80, the February 1981 release, for the Alto II XM with the 3K control RAM
#                   (Diablo 31, OS 19/16). This one comes from Humberto Naves's alto_files
#                   (https://github.com/hsnaves/alto_files, disks/other/fixed: a copy of an archived disk
#                   whose damage he repaired); Diego Gomez Deck pointed us to it.
#
#   Everything comes from one fixed commit of Contralto2 (asprstlk.dsk from one of alto_files) and is
#   checked against the SHA-256 sums below. The ROM and disk contents themselves are Xerox's; Contralto2 distributes them.
#   Existing files are never overwritten: a disk you have used keeps your changes. A ROM file that
#   is already present with the right contents is not downloaded again.
#
#   The disks are used as they come only by setup/setup.rb, which makes from copies of them the disks
#   altorb runs (st72.dsk, shazam.dsk, xmsmall.dsk44, st80.dsk44); it runs this script itself when they
#   are missing.
#
#   Without network access: copy the ROM folder of Contralto2 or ContrAlto here (same layout:
#   AltoI/, AltoII/, ACSOURCE.NEW) or set ALTORB_ROM to it, and copy the disks from Contralto2's
#   Contralto/Disks folder.
require "net/http"
require "uri"
require "digest"
require "fileutils"

REPO   = "jdersch/Contralto2"
COMMIT = "e3681fbc30d129172b4c306aaee8c4e71ae1a458"
RAW    = "https://raw.githubusercontent.com/#{REPO}/#{COMMIT}/"
ROM_DIR = "ContraltoLib/ROM/"
DISK_DIR = "Contralto/Disks/"
ROM_FILES = [
    ["ACSOURCE.NEW", "647c3aa42fff411ac6defdfed78f8038920d8345b17615fe7ced6e0ab82208a8"],
    ["AltoI/00_23.BIN", "3789aca263ff8ef600fcfcbd5596cbf91ed7875cfb5f4f55ca7fab15ba803767"],
    ["AltoI/01_23.BIN", "766f1d768b62fa5403ef007e6ac5f37e7de1ba8ca1fc25410c9b187bead1db5d"],
    ["AltoI/02_23.BIN", "c681a350e643d83f1a85698ae5999155e731c8c33ef1cabfa9497481cabb8fed"],
    ["AltoI/03_23.BIN", "37ee478a97e152d85f51d3a48da726a2f611fdd8167e7e1c2cd0e09d79ae386e"],
    ["AltoI/04_23.BIN", "77fbdc7be0cfc210d74725eba57310abe6768162baf63cfe373d94fcf90f3886"],
    ["AltoI/05_23.BIN", "270a52f15690095ea7c190c8b11d195b118251c1c41ae3b9b7fdf440309df500"],
    ["AltoI/06_23.BIN", "347ec85e17a5da7f3b31ce4c13f9c0c93dbd87dc54d31c042c37a48af28663ca"],
    ["AltoI/07_23.BIN", "4dd871ba30d5702125957f1c1c11846f271baea9b88d32e39c9614f3ddb45482"],
    ["AltoI/10_23.BIN", "3fe72e23e13105b34e09bcfb0a13742793841dbd13983f67e1e55087f9c824b3"],
    ["AltoI/11_23.BIN", "ecee94c83c2f2263573b8ce72c2086f8083eee9a1a5e9e84b5d97d1ab83cec5b"],
    ["AltoI/12_23.BIN", "4dba7051b57c24a7af593c4e93d7f0d5aab4c38ee67164edb1dd3303b5c58113"],
    ["AltoI/13_23.BIN", "61cf0786713a0f236dba3a113ec7f93963306fbff68bbd75eb2f52a2a5ceb636"],
    ["AltoI/14_23.BIN", "d70b92b960e0c21ffc46ec4000ffcd25d18af72448a0e197f044266bab04ac1b"],
    ["AltoI/15_23.BIN", "25062938328bf64019fd43c50e9b9b6fb705faa3903b5472bd7a0962d773721e"],
    ["AltoI/16_23.BIN", "091e96858784e23c0029d6159d5b4153815e11c7c469acab001b6a0d40123feb"],
    ["AltoI/17_23.BIN", "dcfbf1d334a4b0f7176100c71602b1b6cd983296858ba88b10f51c63f6c4ffec"],
    ["AltoI/20_23.BIN", "0ff147cf86bbb66e6a33535b2b464f0d6aa9a9ef195aa7d3468bee86c689fef4"],
    ["AltoI/21_23.BIN", "0d8a0067a156f5470bc24b786ce671a88bc5578d3c384e91fd49b95dc2b3393f"],
    ["AltoI/22_23.BIN", "264af596d51bd1dc05f5295616d06ae7c9c435f68f5965bcb4e6e318b7815175"],
    ["AltoI/23_23.BIN", "fc394df0ff54dc048bd3aeeeb1cc13606a43c537faf81d0479e1ad6a82f07192"],
    ["AltoI/24_23.BIN", "80b3e0f343311681b2b0ac24f3caf6d4559bc127cdd0c45c620ce9c512c91853"],
    ["AltoI/25_23.BIN", "8ad478b6a24c98f4ba5f45a88cf4d046fd45a67d9b336567d8d1f048f7c1bb3a"],
    ["AltoI/26_23.BIN", "f9f36827e6b2fd765bfd202bbb078a77da948f83ba14d93968e9af04be59e076"],
    ["AltoI/27_23.BIN", "a5ce51a82fda23ee44bc77e3c1d11dcc73ec21b920eed9c6b6ce7386b4a6988a"],
    ["AltoI/30_23.BIN", "b8d4f893a2f1d291680abce97856b9743a751e5fddfa34e6d79396db9becf9f6"],
    ["AltoI/31_23.BIN", "44f3577a30bc53b395cfe5cd8deabc2166925a9ee7fb9eabf08e5a37930bf08c"],
    ["AltoI/32_23.BIN", "68e7a8833afd811354bfc2443461dd97e8381ee7bf832c4c1f6c444919bbc1e4"],
    ["AltoI/33_23.BIN", "c5d16b8e91ea55447580f041df2a90dd2b01230317905d4ea22b04c01d9620b3"],
    ["AltoI/34_23.BIN", "5815bc2dc44cdfa13cd024c9f8ea505b032a0d0a68955ebc27a69a925ab7cef6"],
    ["AltoI/35_23.BIN", "3ef88f789957b1caeedc1efb41afaadc6fd5f61e6b1a2c5e887e621f1718cfc0"],
    ["AltoI/36_23.BIN", "d71f59d21caeaede36a5180325afeb5e26eb2a2791e309638996cd08497c4ec6"],
    ["AltoI/37_23.BIN", "12e05462842f7384b158cce0f736997f4e3b5bbf1c3cb8dc5d7921599f4b2215"],
    ["AltoI/C0_23.BIN", "ae180353057a2353977e86eb5c1b6dd34c9950c3fb10f781d2a473cfc33ee724"],
    ["AltoI/C1_23.BIN", "9ca8c405c2dcc332afaea12ece69cd67dda99afe41e280e07076c01215c5a3d9"],
    ["AltoI/C2_23.BIN", "3b552cf99aaa7ca409e6e5eaf3f701ac1fe29d798113ebeb2dcb0cdfce0cba0e"],
    ["AltoI/C3_23.BIN", "9c19079dc8b38c1d0fcf199fe68d321b5d8ee3323ed9ae7cdcb9ca974ab82226"],
    ["AltoII/C0", "b9a3a7a0db67649b9c41f9f4b29e3d91c87f28ab828bce1ad73fa8fe7029302d"],
    ["AltoII/C1", "a71c0c643b6f23fdee24b57e9f62097e89b595916d6614536c0879c816018b55"],
    ["AltoII/C2", "63ccfc51c809fc13ca3617da27345c214a35eef8fdaa734869e59651d6c169ee"],
    ["AltoII/C3", "b9f02ba2b43078b98890213adea47fc0cd583dd37fb1861497c7829c82636a7b"],
    ["AltoII/U52", "7230f373b234736cddd7056288e71210a12afa848a118b783d770d36ea828887"],
    ["AltoII/U53", "b9e2e9ddbdbdf44cda379fc140bcf750af09fa31d1de423adf7d6e091332df67"],
    ["AltoII/U54", "f377946f19e00fe1f1c2a9326affab9dca871c6e0644eedec33f853da0dfc437"],
    ["AltoII/U55", "beca4e339d37adff2fb0c8182ab18a878993d739a6ab7697382b7f6b5471c1ed"],
    ["AltoII/U60", "35658fb0c573cfe55176b15ca0070c12042008495de3199ef801ad063839ca7d"],
    ["AltoII/U61", "f546a2e66bf7eb641612c8743889baaea69acc277391b101b2b716cf7e82ae1d"],
    ["AltoII/U62", "5cd64339d6a2935d198ff3149635d00db001a30750b49cb8495f8c981623f4f5"],
    ["AltoII/U63", "972a287d0941f9c7c25280133a5b68189d4e639ae61eb324e0ef549062cf331c"],
    ["AltoII/U64", "4ae4a6929d2ca8548ffa1509e9e54a2691d49d0944e594acfa491c028dc59b82"],
    ["AltoII/U65", "da3ec1ea008eadbf3ae68575a4397e067bb0da1331cd7f02e4473593814d219b"],
    ["AltoII/U70", "d7bd181e1dc0a6a62a36e97b6b30f7879d9a5ddb5786c703f6da75cd6e185205"],
    ["AltoII/U71", "1173599a35fd1633ffc3c15ea2a2129966d792c2009c2ee5d77a5926236b087a"],
    ["AltoII/U72", "f5dbbab88e7227c37e401de5a8c8a75083ad11d771708b019b0dc70d9ea79c96"],
    ["AltoII/U73", "8af1b8483cf7ee62a7abd803dff1f9d836c4a2d96df509958777dba834fb9cb9"],
    ["AltoII/U74", "5f028346c764ed1d689f73b624d63930e558cf8e3120b7580908d237e7b1948b"],
    ["AltoII/U75", "7aae579e2c30657369a97e308281b2a3720141ffdab8851ba54fb38a1a5378d7"],
].freeze
DISKS = [
  ["animation.dsk", "fbc4742e1e2c61e16337c258bd13082e64d38c8e739e824967a87f688c0437dd", RAW + DISK_DIR],
  ["xmsmall.dsk",   "1b7d31b72022427052401c55f76e01d0e1fe80e67292ac0c92cab16e7a0c5bbe", RAW + DISK_DIR],
  ["asprstlk.dsk",  "b6d4317c8e28b72451b609f97d0c67b151f3578cc2e20ac6cc45fb2a446f6320",
   "https://raw.githubusercontent.com/hsnaves/alto_files/04de73a891b9ff0d2f9b8d4824d3349e50c86ca5/disks/other/fixed/"],
].freeze

def get(path, sha, base = RAW)
  uri = URI(base + path)
  res = Net::HTTP.get_response(uri)
  abort "Failed: #{uri} (HTTP #{res.code})" unless res.is_a?(Net::HTTPSuccess)
  data = res.body.b
  abort "Checksum mismatch: #{path} (the file on GitHub is not the expected one)" unless Digest::SHA256.hexdigest(data) == sha
  data
end

args = ARGV.empty? ? ["all"] : ARGV
valid = %w[all rom disks animation xmsmall asprstlk]
abort "usage: ruby fetch.rb [rom|disks|animation|xmsmall|asprstlk ...]" unless args.all? { |a| valid.include?(a) }
want = []
args.each do |a|
  want |= case a
          when "all" then %w[rom animation xmsmall asprstlk]
          when "disks" then %w[animation xmsmall asprstlk]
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
