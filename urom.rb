# urom.rb — Alto I・Alto II のマイクロコード ROM を読む（読み方は Contralto2 の UCodeMemory.cs に倣う）
#
#   Parts of this file are a Ruby translation of Contralto2 (https://github.com/jdersch/Contralto2):
#     Copyright (c) 2016-2020 Living Computers: Museum+Labs
#     Copyright (c) 2016-2024 Josh Dersch
#   used under the BSD 3-Clause License (the full text is in LICENSE).
module URom
  # ROM の置き場（Contralto2・ContrAlto の ROM フォルダと同じ構成: AltoI/, AltoII/, ACSOURCE.NEW）:
  #   ALTORB_ROM（環境変数）→ このファイルの隣の ROM（rom）→ 今のフォルダの ROM（rom）→ ../ROM（../rom）
  #   （Spinel でコンパイルしたものは __dir__ がコンパイルした場所に固定されるので、動かしたときのために探す）
  def self.dir
    env = ENV["ALTORB_ROM"]
    cands = [File.join(__dir__, "ROM"), File.join(__dir__, "rom"), "ROM", "rom", File.join("..", "ROM"), File.join("..", "rom")]
    cands.unshift(env) if env
    cands.each { |c| return c if File.exist?(File.join(c, "AltoI/00_23.BIN")) }
    ""
  end
  # rel は "AltoI/00_23.BIN" のような ROM フォルダの中の場所。見つからなければ案内して終わる
  def self.path(rel)
    d = dir
    if d == ""
      $stderr.puts "The Alto microcode ROMs were not found. They are needed for microcode loaded with RAMLOAD"
      $stderr.puts "(e.g. SHAZAM) and for the Alto II XM (Smalltalk-76). To get them:"
      $stderr.puts "  ruby fetch.rb              downloads them (and the disks) from Contralto2 on GitHub"
      $stderr.puts "  or copy the ROM folder of Contralto2 or ContrAlto here, or set ALTORB_ROM to it"
      exit 1
    end
    File.join(d, rel)
  end
  def self.amap(i) = (~i) & 0xff
  # 戻り値は「生の」32 ビット（RAM に WRTRAM で書くのと同じ向き）。MicroInstruction へは w ^ 0x00088400
  def self.load_ucode
    rom = Array.new(1024, 0)
    4.times do |blk|
      8.times do |k|
        f = File.binread(path("AltoI/#{blk}#{k}_23.BIN"))      # 00〜07 が 0〜377、10〜17 が 400〜777 …
        bits = 28 - 4 * k
        256.times { |i| rom[blk * 256 + i] |= (f.getbyte(amap(i)) & 0xf) << bits }
      end
    end
    # Contralto2 の MapWord（0xfff77bff を反転）→ 正しい値。RAM の生と揃えるため 0x00088400 を戻す
    rom.map { |w| (w ^ 0xfff77bff) ^ 0x00088400 }
  end

  # Alto II の 2K 語の ROM（ROM0 = 0〜1777 の Nova エミュレーター、ROM1 = 2000〜3777 の Mesa）。Contralto2 の UCodeMemory.cs
  #   ファイルは 1K バイトで、1 バイトに 4 ビット。番地は反転して引く
  ALTO2_FILES = [["U55", 0, 28], ["U64", 0, 24], ["U65", 0, 20], ["U63", 0, 16],
                 ["U53", 0, 12], ["U60", 0, 8], ["U61", 0, 4], ["U62", 0, 0],
                 ["U54", 1024, 28], ["U74", 1024, 24], ["U75", 1024, 20], ["U73", 1024, 16],
                 ["U52", 1024, 12], ["U70", 1024, 8], ["U71", 1024, 4], ["U72", 1024, 0]]
  def self.load_ucode2
    rom = Array.new(2048, 0)
    ALTO2_FILES.each do |f|
      name = f[0].to_s; base = f[1].to_i; bits = f[2].to_i
      data = File.binread(path("AltoII/" + name))
      1024.times { |i| rom[base + i] |= (data.getbyte((~i) & 0x3ff) & 0xf) << bits }
    end
    rom.map { |w| (w ^ 0xfff77bff) ^ 0x00088400 }
  end
end
