# hle_anim.rb — アニメーション版のマイクロコード命令（NLRGCODE）を Ruby で直接行う（速さのため）
#   意味は ATRAPS.SR の代わりのソフトウェア（マイクロコードがないときに使う罠の手続き）に倣い、
#   最後のレジスタの値はマイクロコードの実行と突き合わせて合わせた（tests: hle_check.rb）。
class Alto
  module AnimHLE
    M = 0xFFFF
    NLRGCODE_CRC = 2239217762      # RAMLOAD/N NLRGCODE.MB/F 20/S 0/V で載る 1K 語の CRC32
    def self.rotl(v, n) = n.zero? ? v : ((v << n) | (v >> (16 - n))) & M

    # TRANS（61416）: AC0＝元（4 語ずつ）、AC1＝先、AC2＝幅（語）。4 語の組を 4 行に転置して書く
    #   マイクロコードの拍数（183 × 幅）だけ装置の時間も進める
    def self.trans(a)
      ac = a.ac
      from, into, wid = ac[0], ac[1], ac[2]
      mem = a.mem
      fast = from + 4 * wid < 0o177000 && into + 4 * wid * (wid + 1) < 0o177000
      ptr = from; last = into
      wid.times do
        ptr = (ptr + 4) & M
        if fast
          w0 = mem[ptr - 4]; w1 = mem[ptr - 3]; w2 = mem[ptr - 2]; w3 = mem[ptr - 1]
        else
          w0 = a.rd((ptr - 4) & M); w1 = a.rd((ptr - 3) & M); w2 = a.rd((ptr - 2) & M); w3 = a.rd((ptr - 1) & M)
        end
        # 4 語の同じ位置の 4 ビットを集めて 1 語に（上の 4 ビット → 1 行目 …）
        r0 = (w0 & 0xF000) | ((w1 & 0xF000) >> 4) | ((w2 & 0xF000) >> 8) | ((w3 & 0xF000) >> 12)
        r1 = ((w0 & 0x0F00) << 4) | (w1 & 0x0F00) | ((w2 & 0x0F00) >> 4) | ((w3 & 0x0F00) >> 8)
        r2 = ((w0 & 0x00F0) << 8) | ((w1 & 0x00F0) << 4) | (w2 & 0x00F0) | ((w3 & 0x00F0) >> 4)
        r3 = ((w0 & 0x000F) << 12) | ((w1 & 0x000F) << 8) | ((w2 & 0x000F) << 4) | (w3 & 0x000F)
        [r0, r1, r2, r3].each do |v|
          fast ? mem[into] = v : a.wr(into, v)
          into = (into + wid) & M
        end
        last = into
        into = (into - 4 * wid + 1) & M
      end
      ac[0] = ptr; ac[1] = last; ac[3] = 0
      a.account(183 * wid)
      true
    end

    # VSTORE（62004）: AC0 の値を AC2+1 から AC1 語に書く（BLKS と同じ数え方）。AC2 は AC1 だけ進み、AC1 は 0 になる
    #   AC1 が 0 のとき、マイクロコードは 65536 語書く（同じにする）
    def self.vstore(a)
      ac = a.ac
      v, n, p = ac[0], ac[1], ac[2]
      cnt = n.zero? ? 0x10000 : n
      cnt.times { |k| a.wr((p + 1 + k) & M, v) }
      ac[2] = (p + n) & M; ac[1] = 0
      a.account(19 + 6 * cnt)
      true
    end

    # VORK（62021）: AC1 語について mem[AC2] |= AC0、AC2 += AC3。AC1 は 0 になる（0 なら 65536 回）
    def self.vork(a)
      ac = a.ac
      k, n, p, st = ac[0], ac[1], ac[2], ac[3]
      (n.zero? ? 0x10000 : n).times do
        a.wr(p, a.rd(p) | k); p = (p + st) & M
      end
      ac[1] = 0; ac[2] = p
      a.account(12 + 14 * (n.zero? ? 0x10000 : n))
      true
    end

    # GLUE（61417）: 圧縮した絵を貼る（ATRAPS.SR の PASTE）。AC0＝絵（見出し語の並び、データは +4 から）、
    #   AC1＝書くかどうかのビット列（上から 1 ビットずつ使い、0 になったら終わり）、AC2＝書く先、AC3＝1 行の語数。
    #   見出し語の 4 つの 4 ビット（11-8, 3-0, 15-12, 7-4 の順）が、1 語ずつの書き方を決める
    GREY = [nil, 0xFFFF, 0, 0o122645, 0o122645, 0o122645, 0o122645, 0o122645].freeze
    def self.glue(a)
      ac = a.ac
      box, inhib, posit, wide = ac[0], ac[1], ac[2], (ac[3] - 4) & M
      pttr = (box + 4) & M
      heads = 0
      loop do
        heads += 1
        hdr = a.rd(box); box = (box + 1) & M
        [(hdr >> 8) & 15, hdr & 15, (hdr >> 12) & 15, (hdr >> 4) & 15].each do |nib|
          val = nil
          case nib
          when 0, 11 then nil                                       # 書かずに進む
          when 1..6 then val = GREY[nib]
          when 7..10 then val = GREY[7]
          when 12 then val = a.rd(pttr); pttr = (pttr + 1) & M
          when 13 then val = a.rd(posit) & a.rd(pttr); pttr = (pttr + 1) & M
          when 14 then val = a.rd(posit) | a.rd(pttr); pttr = (pttr + 1) & M
          when 15
            m = a.rd(pttr); d = a.rd((pttr + 1) & M); pttr = (pttr + 2) & M
            val = (a.rd(posit) & m & ~d & M) | d
          end
          a.wr(posit, val) if val && (inhib & 0x8000) != 0
          inhib = (inhib << 1) & M
          posit = (posit + 1) & M
        end
        break if inhib.zero?
        posit = (posit + wide) & M
      end
      ac[0] = (box - 1) & M; ac[1] = inhib; ac[2] = (posit - 1) & M   # マイクロコードは最後の見出し語と最後に書いた語を指して終わる
      a.account(20 + 90 * heads)
      true
    end

    TABLE = { 0o61416 => :trans, 0o62004 => :vstore, 0o62021 => :vork, 0o61417 => :glue }.freeze
  end

  # RAM のマイクロコード命令を Ruby で代わりに行う。行ったら true
  def anim_hle(ir)
    return false if @no_hle
    case ir
    when 0o61416 then AnimHLE.trans(self)
    when 0o62004 then AnimHLE.vstore(self)
    when 0o62021 then AnimHLE.vork(self)
    when 0o61417 then AnimHLE.glue(self)
    else false
    end
  end
  attr_accessor :no_hle
end
