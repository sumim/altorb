# st72_hash.rb — CRUTCH.SR の HASH（アトムのハッシュ）を Nova の演算の意味どおりに写したもの
#   文字列はバッファに [長さ][上位バイト|下位バイト]… と詰め、末尾は NUL。HASH は長さの次の語から読む。
module ST72Hash
  MASK16 = 0xFFFF
  MXATM = 0o3777

  def self.swap(x) = ((x & 0xFF) << 8) | ((x >> 8) & 0xFF)

  # Nova の ADD: 17ビットの和。けた上がりがあればキャリーを反転する
  def self.add(a, b, carry)
    s = a + b
    carry ^= 1 if s > MASK16
    [s & MASK16, carry]
  end

  # 17ビット（キャリー＋16ビット）を左に1ビット回す
  def self.rotl(x, carry) = [((x << 1) & MASK16) | carry, (x >> 15) & 1]

  def self.pack(str)
    bytes = str.bytes + [0]
    bytes << 0 if bytes.length.odd?
    bytes.each_slice(2).map { |h, l| (h << 8) | l }
  end

  def self.hash(str)
    words = pack(str)
    ac3 = 0
    carry = 0
    i = 0
    loop do
      ac0 = words[i]                       # LDA 0,0,2
      ac1 = (~0o377) & MASK16              # LDA 1,RBMSK ; COM 1,1
      r = swap(ac0 & ac1)                  # ANDZS 0,1（キャリー 0）
      carry = 0
      ac1 = r
      break if r.zero?                     # SNR が飛ばなければ HEND
      ac1, carry = add(ac0, ac1, carry)    # ADDS 0,1
      ac1 = swap(ac1)
      s, carry = add(ac1, ac1, carry)      # ADDL 1,1
      ac1, carry = rotl(s, carry)
      ac1, carry = add(ac0, ac1, carry)    # ADD 0,1
      ac3, carry = add(ac1, ac3, carry)    # ADD 1,3
      i += 1                               # INC 2,2
      break if (ac0 & 0o377).zero?         # AND 1,0,SZR（下位バイトが NUL なら HEND）
    end
    ac3 & MXATM                            # HEND
  end
end

if __FILE__ == $0
  # SMALL.PARMS の「HASHES OF TOKENS REFERRED TO BY ASM CODE」との照合
  known = { "." => 0o3270, "(" => 0o240, ")" => 0o2644, ":" => 0o1350, "?" => 0o1774, "%" => 0o624,
            "#" => 0o3614, "CODE" => 0o2662, "TITLE" => 0o513, "DO" => 0o540, "SIZE" => 0o2104,
            "SELF" => 0o1011, "AREC" => 0o2257, "[" => 0o154, "]" => 0o1164, "error" => 0o3407,
            "length" => 0o2157, "eval" => 0o774, "=" => 0o764, "chars" => 0o270, "to" => 0o1100,
            "GLOB" => 0o350, "MESS" => 0o1432, "RETN" => 0o2455, "CLAS" => 0o1261, "&" => 0o3230,
            "+" => 0o3654, "*" => 0o1250, "-" => 0o664, "/" => 0o1674, "<" => 0o2360, ">" => 0o3370,
            "mod" => 0o2264, "or" => 0o2457, "and" => 0o2203, "go" => 0o414, "goto" => 0o1514,
            "turn" => 0o3175, "next" => 0o3163, "contents" => 0o1160, "!" => 0o2604 }
  ok = known.count { |s, h| ST72Hash.hash(s) == h }
  known.each { |s, h| v = ST72Hash.hash(s); puts format("%-9s expected %4o  computed %4o  %s", s, h, v, v == h ? "ok" : "NG") unless v == h }
  puts "Matched #{ok} / #{known.size}"
  puts "USER -> #{ST72Hash.hash('USER').to_s(8)} (in the seed's USER table, the atom bound to itself is 417)"
end
