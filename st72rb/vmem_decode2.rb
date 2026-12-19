# vmem_decode2.rb — ALLDEFS 読み込み後の VMEM まで扱えるように一般化した解読器
#
# vmem_roundtrip.rb（種の VMEM 用）に、次を足したもの:
#   ・アトムの印字名（アトムの枠 → SCLAS の文字列）
#   ・利用者定義のクラス（MASTER を型とする表）とそのインスタンス、活性化
#   ・表の値の記述子ビット（FUNCS.SR GET3: 0=値そのもの, 100000=活性化内の位置, 140000=インスタンス内の位置）
#   ・SCLAS（文字列）, NCLAS（大きな整数）, FPCLAS（浮動小数点）
#   ・ヒープ全体の被覆検査（到達したオブジェクト＋空きリストで隙間・重なりがないか）
#
# 大きさの根拠:
#   表        4 + 2*(mask+1)              FUNCS.SR SGET/GET
#   ベクタ    2 + len                      READ.SR SVALOC（len は番兵 NIL を含む）
#   文字列    2 + (len+1)/2                READ.SR SVALOC
#   NCLAS     2                            FUNCS.SR NEWI
#   FPCLAS    4                            FLOAT.SR .FST
#   インスタンス 1 + クラスの SIZE の値     CODE.SR ISNEWC → MKINSC
#   活性化    クラスの nvars               FUNCS.SR CACT
#   割り付けは偶数語に切り上げ             ALLOC.SR FREEIT

NIL_W = 0o177777; NATMS = 0o4000; MXATM = NATMS - 1
MSAVE = 0o4000; FREE = MSAVE + 4; TOPLEV = MSAVE + 0o10
SINTB = TOPLEV + 2; SINT1 = -0o200; MXNUM = SINTB + 0o1001
RCMSK = 0o177770
FIXED = { 0o5210 => :MASTER, 0o5260 => :NCLAS, 0o5350 => :LSCLA, 0o5430 => :ATCLS,
          0o5470 => :SCLAS, 0o5540 => :ARCLS, 0o5610 => :FPCLAS, 0o5126 => :EMPTY }
AREC_FIELDS = %i[CLAS PC MODE MESS GLOB RETN INST]

Atom     = Struct.new(:hash)
ClassRef = Struct.new(:addr, :name)
RawAddr  = Struct.new(:addr)
Offset   = Struct.new(:kind, :n)            # 表の値が「位置」であるとき
Table    = Struct.new(:addr, :rc, :mask, :nvars, :do_slot, :pairs) do
  def size = 4 + 2 * (mask + 1)
end
Vector   = Struct.new(:addr, :rc, :len, :elems)      { def size = 2 + len }
Str      = Struct.new(:addr, :rc, :len, :bytes)      { def size = 2 + (len + 1) / 2 }
BigNum   = Struct.new(:addr, :rc, :value)            { def size = 2 }
Flo      = Struct.new(:addr, :rc, :words)            { def size = 4 }
Inst     = Struct.new(:addr, :rc, :klass, :fields)   { def size = 1 + fields.size }
Arec     = Struct.new(:addr, :rc, :fields, :locals)  { def size = 7 + locals.size }

require_relative "alto_text"

def o(x) = x.to_s(8)

class Decoder
  attr_reader :objs, :names, :w
  def initialize(words) = (@w = words; @objs = {}; @names = {})

  def run
    @atoms = (0...NATMS).reject { |a| @w[a] == NIL_W }
    @atoms.each { |a| s = val(@w[a]); @names[a] = s.is_a?(Str) ? s.bytes.pack("C*") : s.inspect }
    @top = val(TOPLEV)
    @state = { TLMEM: @w[MSAVE], BHMEM: @w[MSAVE + 1], SELF: val(@w[MSAVE + 2], :arec), VALUE: val(@w[MSAVE + 3]) }
    self
  end
  attr_reader :state, :top, :atoms

  def name(a) = @names[a] || "?#{o(a)}"

  def val(x, hint = nil)
    return nil if x == NIL_W
    return Atom.new(x) if x < NATMS
    return x - SINTB + SINT1 if x.between?(SINTB, MXNUM)
    if FIXED[x]
      # PAGE0 の固定クラスも VMEM 内では表（型 MASTER）。中身が表なら表として読む
      return @w[x] & RCMSK == 0o5210 ? obj(x, :obj) : ClassRef.new(x, FIXED[x])
    end
    obj(x, hint)
  end

  def obj(a, hint)
    if (ob = @objs[a])
      raise "Conflicting interpretations @#{o(a)}: #{ob.class} and #{hint}" if hint == :arec && !ob.is_a?(Arec)
      return ob
    end
    k = @w[a] & RCMSK; rc = @w[a] & 7
    case FIXED[k]
    when :MASTER
      mask = @w[a + 1]
      t = @objs[a] = Table.new(a, rc, mask, @w[a + 2], RawAddr.new(@w[a + 3]), [])
      (mask + 1).times do |i|
        nw = @w[a + 4 + 2 * i]; vw = @w[a + 5 + 2 * i]
        if nw == NIL_W then t.pairs << nil; next end
        fl = nw & ~MXATM & 0o177777
        v = case fl >> 14
            when 2 then Offset.new(:arec, vw)
            when 3 then Offset.new(:inst, vw)
            else val(vw)
            end
        t.pairs << [fl, Atom.new(nw & MXATM), v]
      end
      t
    when :LSCLA
      v = @objs[a] = Vector.new(a, rc, @w[a + 1], [])
      v.elems = (1..v.len).map { |i| val(@w[a + 1 + i]) }
      v
    when :SCLAS
      len = @w[a + 1]
      @objs[a] = Str.new(a, rc, len, @w[a + 2, (len + 1) / 2].pack("n*").bytes.first(len))
    when :NCLAS  then @objs[a] = BigNum.new(a, rc, @w[a + 1])
    when :FPCLAS then @objs[a] = Flo.new(a, rc, @w[a + 1, 3])
    when nil
      cls = val(k, :obj)
      raise "Type #{o(k)} is not a class @#{o(a)}" unless cls.is_a?(Table)
      if hint == :arec
        ar = @objs[a] = Arec.new(a, rc, {}, [])
        ar.fields[:CLAS] = cls
        ar.fields[:PC] = RawAddr.new(@w[a + 1]); ar.fields[:MODE] = @w[a + 2]
        %i[MESS GLOB RETN].each_with_index { |s, i| x = @w[a + 3 + i]; ar.fields[s] = x == a ? :self : val(x, :arec) }
        ar.fields[:INST] = val(@w[a + 6])
        ar.locals = (7...cls.nvars).map { |i| val(@w[a + i]) }
        ar
      else
        sz = lookup(cls, "SIZE")
        raise "Class without SIZE @#{o(k)} (should @#{o(a)} be read as an activation?)" unless sz.is_a?(Integer)
        ins = @objs[a] = Inst.new(a, rc, cls, [])
        ins.fields = (1..sz).map { |i| val(@w[a + i]) }
        ins
      end
    else
      raise "Unsupported type #{FIXED[k]} @#{o(a)}"
    end
  end

  def lookup(tbl, nm)
    pr = tbl.pairs.compact.find { |_, at, _| @names[at.hash] == nm }
    pr && pr[2]
  end

  def show(v)
    case v
    when nil then "nil"
    when Atom then AltoText.to_disp(name(v.hash))
    when Integer then v.to_s
    when ClassRef then "<#{v.name}>"
    when Table then FIXED[v.addr] ? "<#{FIXED[v.addr]}>" : "table@#{o(v.addr)}"
    when Str then AltoText.to_disp(v.bytes.pack("C*")).inspect
    when Offset then "#{v.kind}+#{v.n}"
    when Symbol then v.to_s
    when Table then "table@#{o(v.addr)}"
    when Vector then "(" + v.elems[0...-1].map { |e| e.is_a?(Vector) ? "(...)" : show(e) }.join(" ") + ")"
    when Inst then "inst@#{o(v.addr)}"
    when Arec then "arec@#{o(v.addr)}"
    when BigNum then "big#{v.value}"
    when Flo then "float#{v.words.map { |x| o(x) }}"
    else v.inspect
    end
  end

  # 空きリスト（[次へ, 大きさ]）をたどる
  def free_blocks
    out = []; p = @w[FREE]; seen = {}
    until p == 0 || p == NIL_W || seen[p]
      seen[p] = true; out << [p, @w[p + 1]]; p = @w[p]
    end
    out
  end
end

if __FILE__ == $0
  words = File.binread(ARGV[0] || "VMEM").unpack("n*")
  d = Decoder.new(words).run
  puts "== State block  TLMEM=#{o(d.state[:TLMEM])} BHMEM=#{o(d.state[:BHMEM])} SELF=#{d.show(d.state[:SELF])} VALUE=#{d.show(d.state[:VALUE])}"
  puts "== #{d.atoms.size} atoms"
  puts "== #{d.objs.size} objects: " + d.objs.values.group_by(&:class).map { |k, v| "#{k}=#{v.size}" }.join(" ")
  # USER 表の束縛を一覧
  puts "== USER table (TOPLEV) mask=#{o(d.top.mask)}: #{d.top.pairs.compact.size} bindings"
  d.top.pairs.compact.sort_by { |_, at, _| d.name(at.hash) }.each_slice(4) do |sl|
    puts "   " + sl.map { |fl, at, v| "#{AltoText.to_disp(d.name(at.hash))}=#{v.is_a?(Table) ? "class@#{o(v.addr)}" : d.show(v)[0, 24]}" }.join("   ")
  end
  # 被覆検査
  ext = d.objs.values.map { |ob| [ob.addr, (ob.size + 1) & ~1, ob.class.name] }
  d.free_blocks.each { |a, n| ext << [a, n, "free"] }
  ext.sort!
  lo = ext.first[0]; hi = ext.map { |a, n, _| a + n }.max
  gaps = []; ovl = []; cur = lo
  ext.each { |a, n, k| (a > cur ? gaps << [cur, a - cur] : a < cur ? ovl << [a, k] : nil); cur = [cur, a + n].max }
  puts "== Coverage  #{o(lo)}-#{o(hi)}  object words #{ext.reject { |e| e[2] == 'free' }.sum { |e| e[1] }}  free #{d.free_blocks.size} blocks, #{d.free_blocks.sum { |e| e[1] }} words"
  puts "   gaps: #{gaps.size}, #{gaps.sum { |g| g[1] }} words: #{gaps.first(12).map { |a, n| "#{o(a)}+#{o(n)}" }.join(' ')}"
  puts "   overlaps: #{ovl.size}: #{ovl.first(8).map { |a, k| "#{o(a)}(#{k})" }.join(' ')}"
end
