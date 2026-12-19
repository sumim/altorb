# st72_vm.rb — Smalltalk-72 の評価器を、番地ではなくオブジェクトの網の上に写したもの
#
# 転写元（pablomarx/Smalltalk72 の interpreter/ 以下）:
#   EVAL.SR   EL1 ARET EMODE ERET EFIND AMODE TORI ATORN INS PASRT ACTIV VOID RNIL CONDS
#             FMODE FETCH EVTK BIND RUN MACH QUOT
#   MEM.SR    APC AMPC NEXT PEEK LMPC
#   FUNCS.SR  SGET SPUT GET PUT FIND CACT SRETN SVAL ISIT INDX IVAL INTN QERR
#   CODE.SR   NUM1C RFALSE QUOT1C ATOM1C PUT1C EMPT1C GET1C FET1C MAT1C TO1C EQ1C NULLC
#             APRETC ISNEWC RPT1C AGAINC DONE1C QFETC PEEKC
#   CODE2.SR  STRVEC LEVAL STV1.. KYBDC APLY1C LEECHC FOR1C USRXC
#   CRUTCH.SR USERLC FILINC STOPC
#
# 写し方の約束:
#   ・ラベル 1 つ＝メソッド 1 つ。メソッドは次に飛ぶラベル（Symbol）を返し、run がそれを回す
#   ・活性化レコードの MODE 欄の「Nova の戻り番地」は、戻り先のラベル（Symbol）で表す
#   ・Nova の静的セル（OPIX・VAL1・TSELF など）は VM のインスタンス変数にする（入れ子で壊れる点も同じ）
#   ・参照カウントは持たない（意味に関わらない）。活性化レコードは Ruby のオブジェクト
#   ・表（クラス）の中身は番地どおりの並び（ハッシュの枠と再探索）を保つ。VMEM に書き戻すため
require_relative "st72_reader"

module ST72
  NIL_W = 0o177777; MXATM = 0o3777
  F_AREC = 0o100000; F_INST = 0o140000; FMASK = 0o140000
  CLAS, PC, MODE, MESS, GLOB, RETN, INST, ARG0 = 0, 1, 2, 3, 4, 5, 6, 7

  # ---------- オブジェクト ----------
  class Atom
    attr_reader :a
    def initialize(a) = @a = a
    def inspect = "#<atom #{@a.to_s(8)}>"
  end

  class Tbl                      # 表（クラスの定義・USER 表）。語 0 の型は常に MASTER
    attr_accessor :mask, :nvars, :do_idx, :names, :vals, :role, :id
    def initialize(mask)
      @mask = mask; @nvars = 0; @do_idx = nil
      @names = Array.new(mask + 1); @vals = Array.new(mask + 1)
    end
    def inspect = "#<tbl #{@id || object_id.to_s(36)} #{@role}>"
  end

  class Vec                      # ベクタ（長さは番兵の NIL を含む）
    attr_accessor :e
    def initialize(e) = @e = e
    def len = @e.size
    def inspect = "#<vec #{@e.size}>"
  end

  class Str                      # 文字列（バイトの列）
    attr_accessor :b
    def initialize(b) = @b = b
    def len = @b.size
    def inspect = "#<str #{@b.pack('C*').inspect[0, 30]}>"
  end

  class Inst                     # 利用者クラスのインスタンス
    attr_accessor :klass, :f
    def initialize(k, n) = (@klass = k; @f = Array.new(n))
    def inspect = "#<inst #{@klass&.id}>"
  end

  class Flo                      # 浮動小数点（FLOAT.SR の形式: 符号・指数・32 ビットの仮数。値＝0.M×2^E）
    attr_accessor :neg, :exp, :mant
    def initialize(neg, exp, mant) = (@neg = neg; @exp = exp; @mant = mant)
    # FLDI: 整数から（指数 16 で置いて正規化）
    def self.from_int(n)
      return new(false, 0, 0) if n.zero?
      neg = n < 0; m = n.abs << 16; e = 16
      while m < 0x80000000
        m <<= 1; e -= 1
      end
      new(neg, e, m)
    end
    def zero? = @mant.zero?
    def to_r = zero? ? 0r : Rational(@neg ? -@mant : @mant, 1 << 32) * (2r ** @exp)
    def self.zero = new(false, 0, 0)
    def m = @mant >> 16
    def n = @mant & 0xFFFF

    # FLOAT.SR NORMALIZE: 仮数（32 ビット）の最上位が立つまで左へずらす
    def self.norm(neg, e, mant)
      return zero if mant.zero?
      while mant < 0x80000000
        mant = (mant << 1) & 0xFFFFFFFF; e -= 1
      end
      new(neg, e, mant)
    end

    # FML: 上位×上位＋交差項の上位だけ（下位×下位は捨てる）。正規化は 1 ビットだけ
    def fml(b)
      neg = @neg ^ b.neg; e = @exp + b.exp
      t1 = (m * b.n) >> 16; hi2 = (b.m * n) >> 16
      sum = t1 + hi2; carry = sum > 0xFFFF; sum &= 0xFFFF
      pr = sum + m * b.m
      hi = (pr >> 16) & 0xFFFF; lo = pr & 0xFFFF
      hi = (hi + 1) & 0xFFFF if carry
      if hi & 0x8000 == 0
        hi = ((hi << 1) | (lo >> 15)) & 0xFFFF; lo = (lo << 1) & 0xFFFF; e -= 1
      end
      return Flo.zero if hi.zero?
      Flo.new(neg, e, (hi << 16) | lo)
    end

    # FDV: 上位の除数で 2 回割り、下位の除数の分を補正する（参照 VMEM の値と一致する向きの補正）
    def fdv(b)
      raise STError, "float divide by zero" if b.m.zero?
      neg = @neg ^ b.neg; e = @exp - b.exp
      return Flo.zero if m.zero?
      ac0 = m; ac1 = n; d = b.m
      if ac0 >= d
        ac1 = (ac1 >> 1) | ((ac0 & 1) << 15); ac0 >>= 1; e += 1
      end
      x = (ac0 << 16) | ac1
      m1 = (x / d) & 0xFFFF; rem = x % d
      n1 = ((rem << 16) / d) & 0xFFFF
      pr = b.n * m1; c0 = pr >> 16; c1 = pr & 0xFFFF
      if c0 >= d
        m1 = (m1 - 1) & 0xFFFF; c0 -= d
      end
      q3 = (((c0 << 16) | c1) / d) & 0xFFFF
      diff = n1 - q3
      m1 = (m1 - 1) & 0xFFFF if diff < 0
      lo = diff & 0xFFFF; hi = m1
      if hi & 0x8000 == 0
        hi = ((hi << 1) | (lo >> 15)) & 0xFFFF; lo = (lo << 1) & 0xFFFF; e -= 1
      end
      Flo.new(neg, e, (hi << 16) | lo)
    end

    # FAD / FSB: PRESHIFT で指数をそろえ（小さい方を切り捨てで右へ）、32 ビットで足し引きする
    def fad(b, sub = false)
      bneg = sub ? !b.neg : b.neg
      e1 = @exp; m1 = @mant; m2 = b.mant
      if m1.zero? || m2.zero?
        e1 = b.exp if m1.zero? && !m2.zero?
      elsif e1 != b.exp
        if e1 < b.exp
          sh = b.exp - e1; e1 = b.exp
          m1 = sh > 31 ? 0 : m1 >> sh
          m2 = 0 if sh > 31
        else
          sh = e1 - b.exp
          m2 = sh > 31 ? 0 : m2 >> sh
          m1 = 0 if sh > 31
        end
      end
      if @neg == bneg
        sum = m1 + m2
        if sum > 0xFFFFFFFF
          sum >>= 1; e1 += 1
        end
        Flo.new(@neg, e1, sum & 0xFFFFFFFF)
      else
        diff = m1 - m2; neg = @neg
        if diff < 0
          diff = -diff; neg = !neg
        end
        Flo.norm(neg, e1, diff)
      end
    end

    def fcm(b)
      a = to_r; c = b.to_r
      a < c ? -1 : (a == c ? 0 : 1)
    end

    # FTR: 整数部（指数 <= 0 なら 0、16 を超えれば誤り）
    def trunc
      return 0 if @exp <= 0
      raise STError, "float too large" if @exp > 16
      v = (@mant >> 16) >> (16 - @exp)
      @neg ? -v : v
    end
    def words = [((@exp << 1) | (@neg ? 1 : 0)) & 0xFFFF, @mant >> 16, @mant & 0xFFFF]
    def v = to_r.to_f
    def inspect = "#<flo #{v}>"
  end

  class Arec                     # 活性化レコード
    attr_accessor :clas, :code, :pc, :mode, :mess, :glob, :retn, :inst, :loc
    # pc: 番地の PC＝code の基底+1+pc。次のトークンは code.e[pc]、直前のトークンは code.e[pc-1]
    def initialize(clas)
      @clas = clas; @loc = Array.new([clas.nvars - 7, 0].max)
      @pc = 0; @mode = 2
    end
    def [](off)
      case off
      when CLAS then @clas
      when MODE then @mode
      when MESS then @mess
      when GLOB then @glob
      when RETN then @retn
      when INST then @inst
      else @loc[off - ARG0]
      end
    end
    def []=(off, v)
      case off
      when MESS then @mess = v
      when GLOB then @glob = v
      when RETN then @retn = v
      when INST then @inst = v
      when CLAS then @clas = v
      else @loc[off - ARG0] = v
      end
    end
    def inspect = "#<arec #{object_id.to_s(36)} #{@clas&.id}>"
  end

  class Halt < StandardError; end
  class STError < StandardError; end

  class VM
    attr_reader :atoms, :fixed, :log, :USER, :top, :steps
    attr_accessor :trace

    def initialize(atoms, src)
      @atoms = atoms
      @atomobj = {}
      @fixed = {}
      @src = src; @keyboard = src
      @reader = ST72Reader::Reader.new(self_source, atoms)
      @log = +""
      @EMPTY = Inst.new(nil, 0)
      @steps = 0
      @trace = false
    end

    # ---------- 小道具 ----------
    def atom(x) = (@atomobj[x] ||= Atom.new(x))
    # 機械語が直接使うアトム（SMALL.PARMS の HASHES OF TOKENS）。登録順を乱さないよう intern しない
    QH = { "." => 0o3270, "(" => 0o240, ")" => 0o2644, "_" => 0o2174, ":" => 0o1350, "?" => 0o1774,
           '"' => 0o1210, "%" => 0o624, "#" => 0o3614, "CODE" => 0o2662, "TITLE" => 0o513, "DO" => 0o540,
           "SIZE" => 0o2104, "SELF" => 0o1011, "AREC" => 0o2257, "[" => 0o154, "]" => 0o1164,
           "error" => 0o3407, "length" => 0o2157, "eval" => 0o774, "=" => 0o764, "chars" => 0o270,
           "to" => 0o1100, "GLOB" => 0o350, "MESS" => 0o1432, "RETN" => 0o2455, "CLAS" => 0o1261,
           "!" => 0o2604 }
    def q(name) = atom(QH.fetch(name))
    def name_of(v) = v.is_a?(Atom) ? @atoms.name(v.a) : nil
    def pname(a) = ((@pnames ||= {})[a] ||= Str.new(@atoms.name(a).bytes))

    def self_source
      vm = self
      o = Object.new
      o.define_singleton_method(:getc) { vm.tget }
      o
    end

    # TGET: キーボードかファイル（FILIN 中）から 1 文字
    def tget
      c = @src.getc
      if c.nil? && @src != @keyboard     # FGET: ファイルの終わりでキーボードに戻す
        @src = @keyboard
        c = @src.getc
      end
      raise Halt, "end of input" if c.nil?
      c
    end

    def tput(c) = @log << (c == 13 ? "\n" : c.chr)

    # 読み取り器が返したトークンを VM の値にする
    def lit(t)
      case t
      when Integer then atom(t)
      when ST72Reader::Num then t.value
      when ST72Reader::Flt then Flo.from_int(t.value.to_i)
      when Array then Vec.new(t.map { |x| lit(x) } + [nil])
      end
    end

    # クラス（型）を求める（TORI・ISIT の判定に相当）
    def class_of(v)
      case v
      when nil then nil
      when Atom then @fixed[:ATCLS]
      when Integer then @fixed[:NCLAS]
      when Tbl then @fixed[:MASTER]
      when Vec then @fixed[:LSCLA]
      when Str then @fixed[:SCLAS]
      when Flo then @fixed[:FPCLAS]
      when Inst then v.klass
      when Arec then @fixed[:ARCLS]
      end
    end

    def int16(x) = ((x + 0x8000) & 0xFFFF) - 0x8000

    # IVAL: 整数の値（浮動小数点は整数部）
    def ival(v)
      return v if v.is_a?(Integer)
      return v.trunc if v.is_a?(Flo)
      raise STError, "Non-numeric or undefined operand. (#{v.inspect})"
    end

    # ---------- 表（FUNCS.SR SGET / SPUT / GET / PUT / FIND） ----------
    # SGET: 名前の語をそのまま比べる。戻り値 [見つかったか, 枠の番号]
    def sget(t, nameword)
      i = nameword & t.mask
      start = i
      loop do
        n = t.names[i]
        return [false, i] if n.nil?
        return [true, i] if n == nameword
        i = (i + 1) & t.mask
        return [false, i, :full] if i == start
      end
    end

    def sput(t, nameword, v)
      ok, i, full = sget(t, nameword)
      raise STError, "table overflow." if !ok && (full || !t.names[i].nil?)
      t.names[i] = nameword unless ok
      t.vals[i] = v
      i
    end

    # GET: 活性化 ar の表で名前（アトム）を探す。見つかれば値の場所（[:tbl, t, i] などの組）を返す
    def get(ar, a)
      t = ar.is_a?(Arec) ? ar.clas : ar
      i = a & t.mask; start = i
      loop do
        n = t.names[i]
        return [nil, [:tbl, t, i], nil] if n.nil?
        if (n & MXATM) == a
          case n & FMASK
          when F_INST
            ins = ar.inst
            raise STError, "null instance." if ins.nil?
            return [true, [:inst, ins, t.vals[i]]]
          when F_AREC then return [true, [:arec, ar, t.vals[i]]]
          else return [true, [:tbl, t, i]]
          end
        end
        i = (i + 1) & t.mask
        return [nil, [:tbl, t, i], n] if i == start
      end
    end

    def load(loc)
      k, o, i = loc
      case k
      when :tbl then o.vals[i]
      when :arec then o[i]
      when :inst then o.f[i]
      when :val then o
      end
    end

    def store(loc, v)
      k, o, i = loc
      case k
      when :tbl then o.vals[i] = v
      when :arec then o[i] = v
      when :inst then o.f[i] = v
      else raise "store into #{k}"
      end
    end

    ARTAB = { "AREC" => -1, "SELF" => INST, "MESS" => MESS, "GLOB" => GLOB, "RETN" => RETN, "CLAS" => CLAS }

    # FIND: 自分の表、活性化の欄の名前（最初の活性化だけ）、GLOB の鎖の順に探す
    # 戻り値 [見つかったか, 場所]。失敗のときの場所は最後に調べた表の空き枠（PUT が使う）
    def find(ar, a)
      raise STError, "Non-atomic symbol in lookup." unless a.is_a?(Integer)
      ok, loc, failname = get(ar, a)
      return [true, loc] if ok
      if ar.is_a?(Arec) && (off = ARTAB[@atoms.name(a)])
        return [true, [:val, ar]] if off == -1
        return [true, [:arec, ar, off]]
      end
      cur = ar
      loop do
        nxt = cur.is_a?(Arec) ? cur.glob : nil
        return [false, loc, failname] if nxt.nil?
        cur = nxt
        ok, loc, failname = get(cur, a)
        return [true, loc] if ok
      end
    end

    # PUT: 見つかればそこへ、見つからなければ最後の表の空き枠に名前ごと入れる
    def put(ar, a, v)
      ok, loc, failname = find(ar, a)
      if ok
        store(loc, v)
      else
        raise STError, "table overflow." unless failname.nil?
        _, t, i = loc
        t.names[i] = a; t.vals[i] = v
      end
    end

    def sval(v) = @VALUE = v

    # ---------- 活性化の下請け（MEM.SR） ----------
    def apc(ar = @SELF)
      tok = ar.code.e[ar.pc]
      ar.pc += 1 unless tok.nil?
      tok
    end

    def ampc = apc(@SELF.mess)
    def axpc = apc(@MESSX)

    def peek(tok, m = @SELF.mess)
      t = m.code.e[m.pc]
      if !t.nil? && same?(t, tok)
        m.pc += 1 unless same?(tok, q("."))
        [true, t]
      else
        [false, t]
      end
    end

    def same?(x, y) = x.equal?(y) || (x.is_a?(Integer) && x == y)
    def is?(tok, name) = tok.is_a?(Atom) && (QH[name] ? tok.a == QH[name] : @atoms.name(tok.a) == name)

    # ---------- 評価のループ ----------
    def boot(top)
      @top = top
      @SELF = top
      @VALUE = nil
    end

    def run(limit = Float::INFINITY)
      lbl = :EL1
      while lbl
        @steps += 1
        raise Halt, "step limit" if @steps > limit
        lbl = send(lbl)
      end
    end

    # ---------- EVAL.SR ----------
    def EL1
      m = @SELF.mode
      return :EMODE if m == 2
      return :AMODE if m == 3
      @SELF.mode = 2                 # Nova 戻り
      m
    end

    def ARET
      ok, t = peek(q("."))
      return :ERET if ok || t.nil?
      @SELF.mode = 3
      :EL1
    end

    def EMODE
      tok = apc
      if is?(tok, ".")
        sval(nil); return :EMODE
      end
      return code_dispatch if is?(tok, "CODE")
      @TOKEN = tok
      @MESSX = @GLOBX = @SELF
      trace_tok(tok) if @trace
      return :FMODE if is?(tok, ":")
      return :MACH if is?(tok, "%")
      return :FARET if is?(tok, "!")
      return :EFIND unless tok.nil?
      sval(@SELF.inst) unless @SELF.inst.nil?
      :ERET
    end

    def trace_tok(tok)
      d = 0; a = @SELF; (d += 1; a = a.retn) while a.retn
      $stderr.puts "#{'  ' * [d, 30].min}#{show(tok)}"
    end

    def FARET
      @SELF.mode = :ARET_AFTER_FETCH
      @TOKEN = apc
      :EFIND
    end
    def ARET_AFTER_FETCH = :ARET

    def ERET
      return :USRX unless sretn
      return :ERET if @SELF.mode == 3
      :EL1
    end

    # SRETN: 呼び出し元へ戻る。頂上なら false
    def sretn
      r = @SELF.retn
      return false if r.nil?
      @SELF = r
      true
    end

    def EFIND
      tok = @TOKEN
      return :TORI unless tok.is_a?(Atom)
      return :CONDS if is?(tok, "?")
      return :QUOT if is?(tok, '"')
      ok, loc = find(@GLOBX, tok.a)
      raise STError, "symbol has no value: #{@atoms.name(tok.a).inspect}" unless ok
      @TOKEN = load(loc)
      :TORI
    end

    def AMODE
      return :ERET if @VALUE.nil?
      @GLOBX = @SELF.glob
      @MESSX = @SELF.mess
      @TOKEN = @VALUE
      :TORI
    end

    def TORI
      t = @TOKEN
      if t.nil?
        sval(nil); return :EL1                       # RNIL
      end
      return :PASRT if t.is_a?(Arec)
      if t.is_a?(Tbl)                                 # テンプレート（クラス）を走らせる
        @INSTX = nil; @CLASX = t
        return :ACTIV
      end
      if t.is_a?(Integer)                             # 数（小整数・大きな整数）
        @CLASX = @fixed[:NCLAS]
        nxt = @MESSX.code.e[@MESSX.pc]
        return :PASRT if nxt.nil? || is?(nxt, ".")    # VOID
        return :PASRT if is?(nxt, "]") || is?(nxt, "?")
      else
        @CLASX = class_of(t)
      end
      @INSTX = t
      :ACTIV
    end

    def PASRT
      sval(@TOKEN)
      return :ERET if @SELF.mode == 3
      :EL1
    end

    def ACTIV
      @RETNX = @SELF
      raise STError, "Smalltalk is confused. (class nil for #{@TOKEN.inspect})" if @CLASX.nil?
      ar = Arec.new(@CLASX)
      ar.mode = 2; ar.inst = @INSTX; ar.retn = @RETNX; ar.glob = @GLOBX; ar.mess = @MESSX
      @SELF = ar
      code = @CLASX.vals[@CLASX.do_idx]
      raise STError, "Code vector missing." unless code.is_a?(Vec)
      ar.code = code; ar.pc = 0
      :EL1
    end

    def void?(m = @MESSX)
      t = m.code.e[m.pc]
      t.nil? || is?(t, ".")
    end

    def CONDS
      v = axpc
      raise STError, "Code vector missing. (?)" unless v.is_a?(Vec)
      @MESSX.code = v; @MESSX.pc = 0
      :EL1
    end

    def FMODE
      nxt = @SELF.code.e[@SELF.pc]
      if !nxt.nil? && is?(nxt, '"')
        apc; sval(ampc); return :BIND
      end
      if !nxt.nil? && is?(nxt, "#")
        apc
        tok = ampc
        if tok.is_a?(Atom)
          ok, loc = find(@SELF.glob, tok.a)
          tok = ok ? load(loc) : nil
        end
        sval(tok); return :BIND
      end
      @SELF.mode = :BIND
      :FETCH
    end

    def FETCH
      @TOKEN = ampc
      :EVTK1
    end

    # EVTK: TOKEN を評価して ret に戻る（MODE に戻り先を入れる）
    def evtk(tok, ret)
      @TOKEN = tok
      @SELF.mode = ret
      :EVTK1
    end

    def EVTK1
      @GLOBX = @SELF.glob
      @MESSX = @SELF.mess
      :EFIND
    end

    def BIND
      tok = apc
      return :EL1 if tok.nil? || is?(tok, ".")
      @MESSX = @GLOBX = @SELF
      put(@SELF, tok.a, @VALUE)
      :RUN
    end

    def RUN
      return :EL1 if void?
      @TOKEN = @VALUE
      :TORI
    end

    def MACH
      tok = apc
      ok, pkt = peek(tok)
      return :EMODE if ok
      loop do
        e = @SELF.code.e; k = @SELF.pc
        return mach1 unless is?(e[k], "?")           # NEXT: 「∢tok」の次が「⇒」か
        t = k + 2                                    # ⇒ と節を飛ばした位置
        unless is?(e[t], "%")
          @SELF.pc = t; return :EL1                  # MACH2
        end
        @SELF.pc = t + 1                             # ∢ を食べる
        nt = apc
        if same?(nt, pkt)
          ampc; return :EMODE
        end
      end
    end

    def mach1
      sval(@EMPTY)
      :RUN
    end

    def QUOT
      sval(axpc)
      :RUN
    end

    # ---------- 頂上（CRUTCH.SR / CODE2.SR USRXC） ----------
    def USRX
      @SELF.mode = 2
      ok, i = sget(@SELF.clas, q("DO").a)
      raise STError, "no DO" unless ok
      @SELF.code = @SELF.clas.vals[i]; @SELF.pc = 0
      :EL1
    end

    # ---------- CODE ----------
    def code_dispatch
      n = ival(apc)
      m = "code#{n}"
      raise NotImplementedError, "CODE #{n}" unless respond_to?(m, true)
      send(m)
    end

    def rfalse
      ok, = peek(q("?"))
      if ok
        ampc; sval(@EMPTY); return :ERET
      end
      sval(@EMPTY); :ARET
    end

    def rself
      sval(@SELF.inst); :ERET
    end

    def intnr(x)
      sval(int16(x)); :ERET
    end

    # CODE 1 REPEAT
    def code1 = evtk(@SELF[ARG0], :RPTX)
    def RPTX = code1

    # CODE 6 AGAIN / CODE 25 DONE
    def poprp
      loop do
        m = @SELF.mode
        return m if m == :RPTX || m == :FORX
        raise STError, "I couldn't find an enclosing repeat" unless sretn
      end
    end

    def code6
      m = poprp
      m == :RPTX ? :RPTX : :FORX
    end

    def code25
      sval(@SELF[ARG0])
      poprp
      :ERET
    end

    # CODE 7 USERL: 前の値を表示し、次の 1 回分を読んで PC に据える
    def code7
      @log << "#{show(@VALUE)}\n"
      @SELF[ARG0] = nil
      lst = @reader.read
      raise Halt, "end of input" if lst.nil?
      v = lit(lst)
      @SELF[ARG0] = v
      @SELF.code = v; @SELF.pc = 0
      @reads = (@reads || 0) + 1
      :EL1
    end

    # CODE 8 STOP
    def code8 = raise(Halt, "STOP")

    # CODE 16 FILIN: 名前（アトム）のファイルを TGET にする
    def code16
      nm = @SELF[ARG0]
      raise STError, "filin choked!" unless nm.is_a?(Atom)
      @src = @files.fetch(@atoms.name(nm.a)) { raise STError, "filin choked! #{@atoms.name(nm.a)}" }
      :EL1
    end
    attr_writer :files

    # CODE 2 READ
    def code2
      lst = @reader.read
      sval(lit(lst)); :ARET
    end

    # CODE 9 QUOTE（☞ のクラス）
    def code9
      sval(ampc); :ARET
    end

    # CODE 4 NUMBER
    NUMOPS = %w[& + * - / = \x0E < \x01 \x1A > mod]
    def code4
      return :EL1 if @SELF.inst.nil?
      ok, t = peek(q("."))
      return rself if ok
      idx = t.is_a?(Atom) ? NUMOPS.index(@atoms.name(t.a)) : nil
      return :EL1 if idx.nil?
      if idx == 0
        ampc
        ok, t2 = peek(q("."))
        raise STError, "Smalltalk is confused." if ok
        j = t2.is_a?(Atom) ? %w[/ + * -].index(@atoms.name(t2.a)) : nil
        raise STError, "Smalltalk is confused. (&)" if j.nil?
        idx = 11 + j + 1
      end
      ampc
      @SELF[ARG0] = idx
      @SELF.mode = :FVAL2
      :FETCH
    end

    def FVAL2
      opix = @SELF[ARG0]
      v = @VALUE
      return rfalse if v.equal?(@EMPTY) && opix.between?(5, 10)   # CKCMP: 比較なら false が勝つ
      if v.is_a?(Integer) then val1 = v
      elsif v.is_a?(Flo) then val1 = v.trunc
      else
        return rfalse if opix == 5                  # EQT: = は false
        return rself if opix == 6                   # ≠ は SELF
        ival(v)
      end
      me = ival(@SELF.inst)
      case opix
      when 1 then intnr(me + val1)
      when 2 then intnr(me * val1)
      when 3 then intnr(me - val1)
      when 4
        raise STError, "divide by zero" if val1.zero?
        q = me.abs / val1.abs
        intnr((me < 0) ^ (val1 < 0) ? -q : q)
      when 5 then me == val1 ? rself : rfalse
      when 6 then me != val1 ? rself : rfalse
      when 7 then me < val1 ? rself : rfalse
      when 8 then me <= val1 ? rself : rfalse
      when 9 then me >= val1 ? rself : rfalse
      when 10 then me > val1 ? rself : rfalse
      when 11 then intnr(modc(me, val1))
      when 12                                       # &/ シフト
        x = me & 0xFFFF
        x = val1 >= 0 ? (x << val1) : (x >> -val1)
        intnr(x & 0xFFFF)
      when 13 then intnr(me | val1)
      when 14 then intnr(me & val1)
      when 15 then intnr(me ^ val1)
      end
    end

    def modc(x, m)
      m = m.abs
      r = x.abs % m
      r != 0 && x < 0 ? m - r : r
    end

    # CODE 5 ISNEW?
    def code5
      g = @SELF.glob
      return rfalse unless g.inst.nil?
      cls = g.clas
      ok, i = sget(cls, q("SIZE").a)
      n = ok ? ival(cls.vals[i]) : 0
      ok2, ti = sget(cls, q("TITLE").a)
      ins = if ok2 && is?(cls.vals[ti], "falseclass") && @EMPTY.klass.nil?
              @EMPTY.klass = cls; @EMPTY.f = Array.new(n); @EMPTY
            else
              Inst.new(cls, n)
            end
      g.inst = ins
      :ERET
    end

    # CODE 11 EMPTY（false のクラス）
    def code11
      @SELF.inst = @EMPTY if @SELF.inst.nil?
      t = @SELF.mess.code.e[@SELF.mess.pc]
      return rself if t.nil? || is?(t, ".")
      idx = t.is_a?(Atom) ? %w[? or and > = <].index(@atoms.name(t.a)) : nil
      return :EL1 if idx.nil?
      if idx == 0
        ampc; ampc; return rself
      end
      @SELF[ARG0] = idx
      ampc
      @SELF.mode = :EMPT3
      :FETCH
    end

    def EMPT3
      op = @SELF[ARG0]; @SELF[ARG0] = nil
      return rself unless op == 1                   # or 以外は SELF（false）
      :ERET                                         # or は引数の値
    end

    # CODE 12 PUT
    def code12
      name = @SELF[ARG0 + 1]; val = @SELF[ARG0 + 2]; t = @SELF[ARG0]
      raise STError, "PUT into non-table #{t.inspect}" unless t.is_a?(Tbl)
      sput(t, name.a, val)
      fixdo(t) if is?(name, "DO")
      :ERET
    end

    def fixdo(t) = (t.do_idx ||= sget(t, q("DO").a)[1])

    # CODE 28 GET
    def code28
      t = @SELF[ARG0]
      return (sval(nil); :ERET) unless t.is_a?(Tbl)
      ok, i = sget(t, @SELF[ARG0 + 1].a)
      sval(ok ? t.vals[i] : nil)
      :ERET
    end

    # CODE 13 APPLY-RETURN（⇑ のクラス）
    def code13
      @SELF.mode = :APR1
      :FETCH
    end
    def APR1
      g = @SELF.glob
      loop do
        raise STError, "Smalltalk is confused." unless sretn
        break if @SELF.equal?(g)
      end
      :ARET
    end

    # CODE 15 EQ
    def code15
      @SELF.mode = :EQ2
      :FETCH
    end
    def EQ2
      @SELF[ARG0] = @VALUE
      @SELF.mode = :EQ3
      :FETCH
    end
    def EQ3
      a = @SELF[ARG0]; b = @VALUE
      (a.equal?(b) || (a.is_a?(Integer) && a == b)) ? :ERET : rfalse
    end

    # CODE 37 NULL
    def code37 = @SELF[ARG0].nil? ? :ERET : rfalse

    # CODE 17 MATCH（∢ のクラス）
    def code17
      tok = ampc
      ok, = peek(tok, @SELF.glob.mess)
      ok ? :ERET : rfalse
    end

    # CODE 18 FETCH（: のクラス）
    def code18
      g = @SELF.glob
      @TOKEN = apc(g.mess)
      @MESSX = g.mess
      @GLOBX = g.glob
      ok, = peek(q('"'))
      return fetq if ok
      ok, = peek(q("#"))
      if ok
        tok = @TOKEN
        return fetq unless tok.is_a?(Atom)
        f, loc = find(@GLOBX, tok.a)
        sval(f ? load(loc) : nil)
        return :FET2
      end
      @SELF.mode = :FET2
      :EFIND
    end
    def fetq
      sval(@TOKEN); :FET2
    end
    def FET2
      g = @SELF.glob
      tok = ampc
      return :ERET if tok.nil? || is?(tok, ".")
      put(g, tok.a, @VALUE)
      :ARET
    end

    # CODE 36 QUOTED FETCH / CODE 39 PEEK（⚿）
    def code36
      m = @SELF.glob.mess
      v = m.code.e[m.pc]
      m.pc += 1 unless v.nil?
      sval(v); :ARET
    end
    def code39
      m = @SELF.glob.mess
      sval(m.code.e[m.pc]); :ARET
    end

    # CODE 19 TO
    def code19
      name = ampc
      @SELF[ARG0] = name
      m = @SELF.mess
      k = m.pc; cnt = 0
      cnt += 1 while m.code.e[k + cnt].is_a?(Atom)
      x = cnt + 3; mask = 0
      while x > 0
        mask = (mask << 1) | 1; x >>= 1
      end
      t = Tbl.new(mask)
      flags = [F_AREC, F_INST, 0]; boffs = [ARG0, 0, nil]
      sizes = (@tosizes ||= [0, 0, 0])            # ARSIZ・INSIZ・CLSIZ は静的セル。前の to の値が残る（原典どおり）
      ft = 0; toct = 0
      code = nil
      loop do
        tok = ampc
        unless tok.is_a?(Atom)
          code = tok; break
        end
        if is?(tok, ":")
          sizes[ft] = toct; toct = 0
          ft += 1 if ft < 2
          next
        end
        v = boffs[ft].nil? ? nil : boffs[ft] + toct
        sput(t, tok.a | flags[ft], v)
        toct += 1
      end
      sizes[ft] = toct
      t.do_idx = sput(t, q("DO").a, code)
      sput(t, q("SIZE").a, sizes[1]) if sizes[1] != 0
      t.nvars = sizes[0] + ARG0
      sval(name)
      sput(t, q("TITLE").a, name)
      put(@SELF, name.a, t)
      nm = @atoms.name(name.a)
      role = { "class" => :MASTER, "number" => :NCLAS, "vector" => :LSCLA, "atom" => :ATCLS,
               "string" => :SCLAS, "arec" => :ARCLS, "float" => :FPCLAS }[nm]
      if role && !@fixed[role]
        @fixed[role] = t; t.role = role
      end
      t.id = nm
      :EL1
    end

    # CODE 29 ATOM
    def code29
      ins = @SELF.inst
      if ins.nil?
        @SELF.mode = :NEWAT2
        return :FETCH
      end
      ok, t = peek(q("_"))
      if ok
        @SELF.mode = :ATM2
        return :FETCH
      end
      if is?(t, "chars")
        ampc
        sval(pname(ins.a)); return :ARET
      end
      if is?(t, "eval")
        ampc
        f, loc = find(@SELF.glob, ins.a)
        sval(f ? load(loc) : nil); return :ARET
      end
      if is?(t, "=")
        ampc
        @SELF.mode = :ATM5
        return :FETCH
      end
      rs1
    end
    def ATM2
      put(@SELF.glob, @SELF.inst.a, @VALUE)
      :ERET
    end
    def ATM5 = @SELF.inst.equal?(@VALUE) ? :ERET : rfalse
    def NEWAT2
      s = @VALUE
      raise STError, "atom of non-string" unless s.is_a?(Str)
      sval(atom(@atoms.intern(s.b.pack("C*"))))
      :ARET
    end

    def rs1
      ok, t = peek(q("."))
      return :EL1 if ok || !t.nil?
      rself
    end

    # CODE 10 APPLY
    def code10
      a1 = @SELF[ARG0 + 1]
      if a1.nil?
        @SELF.mess = @SELF.glob.mess
      else
        raise STError, "apply to non-vector" unless a1.is_a?(Vec)
        @SELF.code = a1; @SELF.pc = 0
        @SELF.mode = 3
        @SELF.mess = @SELF
      end
      sval(@SELF[ARG0])
      :ARET
    end

    # CODE 20 KYBD / TTY
    def code20
      ok, = peek(q("_"))
      if ok
        @SELF.mode = :OUTPT2
        return :FETCH
      end
      if ival(@VALUE).zero?
        sval(tget); return :ARET
      end
      sval(@EMPTY); rfalse                           # KBCK: いつも空
    end
    def OUTPT2
      tput(ival(@VALUE) & 0xFF); :ERET
    end

    # CODE 24 FOR
    def code24
      sval(nil)
      step = ival(@SELF[ARG0 + 1]); start = ival(@SELF[ARG0 + 4])
      fval = int16(start - step)
      var = @SELF[ARG0 + 3]
      if var.nil?                                     # ITSADO: do の誘導変数は var の欄そのものに置く
        @SELF[ARG0 + 3] = fval
        loc = [:arec, @SELF, ARG0 + 3]
      else
        put(@SELF.glob, var.a, fval)
        _, loc = find(@SELF.glob, var.a)
      end
      @SELF[ARG0] = loc
      :FORLP
    end
    def FORLP
      loc = @SELF[ARG0]
      step = ival(@SELF[ARG0 + 1]); stop = ival(@SELF[ARG0 + 2])
      v = int16(ival(load(loc)) + step)
      store(loc, v)
      a, b = step < 0 ? [-v, -stop] : [v, stop]
      return :ERET unless a <= b
      evtk(@SELF[ARG0 + 5], :FORX)
    end
    def FORX = :FORLP

    # CODE 3 STRING/VECTOR
    def code3
      ins = @SELF.inst
      return stv4 if ins.nil?
      if ins.is_a?(Vec)
        m = @SELF.mess
        k = m.pc
        last = k > 0 ? m.code.e[k - 1] : m.code.len
        if last.equal?(ins)
          prev = k > 1 ? m.code.e[k - 2] : (k == 1 ? m.code.len : nil)
          return leval unless is?(prev, '"')
        end
      end
      ok, t = peek(q("["))
      return stv1 if ok
      if is?(t, "length")
        ampc; sval(ins.len); return :ARET
      end
      if is?(t, "eval") && ins.is_a?(Vec)
        ampc; return leval
      end
      return pasrt_inst if t.nil? || is?(t, ".") || is?(t, "?")
      apc; apc
      :EL1
    end

    def pasrt_inst
      sval(@SELF.inst); :ERET
    end

    def leval
      @SELF.code = @SELF.inst; @SELF.pc = 0
      @SELF[ARG0] = @SELF.mess
      @SELF.mess = @SELF
      sval(nil)
      :LEVLP
    end

    def LEVLP
      ok, t = peek(q("."))
      if ok
        ampc; sval(nil); return :LEVLP
      end
      if t.nil?
        @SELF.mess = @SELF[ARG0]
        return :ARET
      end
      @SELF.mode = :LEVLP
      :FETCH
    end

    def stv1
      @SELF.mode = :STV1B
      :FETCH
    end
    def STV1B
      @SELF[ARG0] = @VALUE
      @subsc = ival(@VALUE)
      ok, t = peek(q("]"))
      return bound if ok
      raise STError, "Missing right bracket." unless is?(t, "to")
      ampc
      apc; c = apc
      @SELF.code = c; @SELF.pc = 0
      :EL1
    end

    def bound
      ins = @SELF.inst
      raise STError, "Subscript out of bounds" unless @subsc > 0 && @subsc <= ins.len
      ok, = peek(q("_"))
      if ok
        @SELF.mode = :STVST
        return :FETCH
      end
      if ins.is_a?(Vec)
        sval(ins.e[@subsc - 1])
      else
        sval(ins.b[@subsc - 1])
      end
      :ARET
    end

    def STVST
      sub = ival(@SELF[ARG0]); ins = @SELF.inst
      if ins.is_a?(Vec)
        ins.e[sub - 1] = @VALUE
      else
        ins.b[sub - 1] = ival(@VALUE) & 0xFF
      end
      :ARET
    end

    def stv4
      @SELF.mode = :STV4B
      :FETCH
    end
    def STV4B
      n = ival(@VALUE)
      raise STError, "Subscript out of bounds" if n < 0
      obj = @SELF.clas.equal?(@fixed[:LSCLA]) ? Vec.new(Array.new(n)) : Str.new(Array.new(n, 0o377))
      @SELF.inst = obj
      sval(obj)
      :ERET
    end


    # ---------- CODE 22 SEQUENCE（stream。READ.SR SEQCOD） ----------
    # インスタンスの欄: f[0]=i（位置） f[1]=s（入れ物の文字列かベクタ） f[2]=l（上限）
    def code22
      ok, t = peek(q("_"))
      if ok
        @SELF.mode = :SEQLA2
        return :FETCH
      end
      if is?(t, "contents")
        ampc
        st = @SELF.inst
        n = ival(st.f[0]); buf = st.f[1]
        sval(buf.is_a?(Vec) ? Vec.new(buf.e[0, n]) : Str.new(buf.b[0, n]))
        return :ARET
      end
      if is?(t, "next")
        ampc
        sval(seq_next(@SELF.inst))
        return :ARET
      end
      :EL1
    end

    def SEQLA2
      st = @SELF.inst
      v = @VALUE
      if st.f[1].is_a?(Vec)
        seq_put(st, v)
      elsif v.is_a?(Str)
        v.b.dup.each { |c| seq_put(st, c) }
      else
        seq_put(st, ival(v) & 0xFF)
      end
      :ERET
    end

    # SEQPB: 1 つ足す。溢れたら 3/2 倍に伸ばす（GROW）
    def seq_put(st, x)
      ptr = ival(st.f[0]) + 1
      buf = st.f[1]
      if ptr > buf.len
        n = buf.len * 3 / 2
        nb = buf.is_a?(Vec) ? Vec.new(buf.e + Array.new(n - buf.len)) : Str.new(buf.b + Array.new(n - buf.len, 0o377))
        st.f[1] = buf = nb
        st.f[2] = n
      end
      st.f[0] = ptr
      buf.is_a?(Vec) ? buf.e[ptr - 1] = x : buf.b[ptr - 1] = x
    end

    def seq_next(st)
      i = ival(st.f[0]); l = ival(st.f[2]); buf = st.f[1]
      return(buf.is_a?(Vec) ? nil : 0) unless i < l
      st.f[0] = i + 1
      buf.is_a?(Vec) ? buf.e[i] : buf.b[i]
    end


    # ---------- CODE 42 FLOAT（FPCLAS.SR） ----------
    FOPS = ["+", "-", "*", "/", "<", "=", "\x01", ">", "\x0E", "\x1A"]
    def code42
      case ival(@VALUE)
      when 0
        if @SELF.inst.nil?
          @SELF.mode = :FISNW
          return :FETCH
        end
        ok, t = peek(q("."))
        return rself if ok || t.nil?
        idx = t.is_a?(Atom) ? FOPS.index(@atoms.name(t.a)) : nil
        return :EL1 if idx.nil?
        @SELF[ARG0] = idx
        ampc
        @SELF.mode = :FOPS2
        :FETCH
      when 1
        sval(@SELF.inst.trunc); :ARET
      when 2
        x = @SELF.inst
        sval(x.fad(Flo.from_int(x.trunc), true)); :ARET
      end
    end
    def FISNW
      sval(Flo.from_int(ival(@VALUE))); :ARET
    end
    def FOPS2
      idx = ival(@SELF[ARG0])
      arg = @VALUE
      if arg.equal?(@EMPTY)
        return :ERET if idx > 3
        ival(arg)
      end
      arg = Flo.from_int(ival(arg)) unless arg.is_a?(Flo)
      me = @SELF.inst
      case idx
      when 0 then sval(me.fad(arg)); :ARET
      when 1 then sval(me.fad(arg, true)); :ARET
      when 2 then sval(me.fml(arg)); :ARET
      when 3 then sval(me.fdv(arg)); :ARET
      else
        c = me.fcm(arg)
        code = c < 0 ? 1 : (c == 0 ? 2 : 4)
        (code & (idx - 3)) == code ? rself : rfalse
      end
    end


    # ---------- CODE 21 TURTLE（TURTL.SR TURTLC。描画はまだ持たない） ----------
    def code21
      return :EL1 if @SELF.inst.nil?
      ok, t = peek(q("."))
      return pasrt_inst if ok || t.nil?
      raise NotImplementedError, "turtle #{show(t)}" if %w[go goto turn].include?(name_of(t))
      :EL1
    end


    # ---------- CODE 40 SUBSTRECTOR（SSCAN.SR SSCODC） ----------
    # 活性化の欄: op byte s lb ub s2 lb2 ub2（ARG0 から順に）。結果を VALUE に置いて EVAL に戻る
    def code40
      a = (0..7).map { |i| @SELF[ARG0 + i] }
      op = ival(a[0]); byte = a[1]; s1 = a[2]; s2 = a[5]
      isstr = s1.is_a?(Str)
      byte = ival(byte) if isstr
      el = ->(s) { s.is_a?(Str) ? s.b : s.e }
      # BOUND: 文字列かベクタのときだけ lb を 1 以上、ub を長さ以下にする（op 0〜4 では s2 は使わず、何が入っていてもよい）
      sv = ->(s) { s.is_a?(Str) || s.is_a?(Vec) }
      lb1 = ival(a[3]); ub1 = ival(a[4])
      lb1, ub1 = [lb1, 1].max, [ub1, s1.len].min if sv.(s1)
      lb2 = ub2 = nil
      unless s2.nil?
        lb2 = ival(a[6]); ub2 = ival(a[7])
        lb2, ub2 = [lb2, 1].max, [ub2, s2.len].min if sv.(s2)
      end
      e1 = el.(s1)
      eqf = ->(x) { isstr ? x == byte : same?(x, byte) }
      case op
      when 0
        (lb1..ub1).each { |i| e1[i - 1] = byte }
        sval(byte)
      when 1, 2, 3, 4
        rng = (lb1..ub1).to_a
        rng.reverse! if op == 2 || op == 4
        want = op <= 2
        r = rng.find { |i| eqf.(e1[i - 1]) == want } || 0
        sval(r)
      when 5, 6
        src, sl, su, dst, dl, du = op == 5 ? [s2, lb2, ub2, s1, lb1, ub1] : [s1, lb1, ub1, s2, lb2, ub2]
        n = [su - sl + 1, du - dl + 1].min
        if n >= 1
          es = el.(src); ed = el.(dst)
          chunk = es[sl - 1, n]
          ed[dl - 1, n] = chunk
        end
        sval(dst)
      else raise STError, "bad substr op #{op}"
      end
      :EL1
    end


    # ---------- CODE 26 MEM（実メモリの読み書き。読み込み中は 0 と仮定し、書き込みは記録だけ） ----------
    def core = (@core ||= Hash.new(0))
    def code26
      ok, = peek(q("_"))
      if ok
        @SELF.mode = :MEM1A
        return :FETCH
      end
      adr = ival(@SELF[ARG0]) & 0xFFFF
      (@memlog ||= []) << [:read, adr]
      sval(int16(core[adr])); :ERET
    end
    def MEM1A
      adr = ival(@SELF[ARG0]) & 0xFFFF
      v = @VALUE.is_a?(Integer) ? @VALUE & 0xFFFF : @VALUE
      (@memlog ||= []) << [:write, adr, v]
      core[adr] = v.is_a?(Integer) ? v : 0
      :ERET
    end
    attr_reader :memlog

    # ---------- 表示 ----------
    def show(v, depth = 0)
      case v
      when nil then "nil"
      when Atom then @atoms.name(v.a).inspect[1..-2]
      when Integer then v.to_s
      when Vec then depth > 2 ? "(...)" : "(" + v.e[0...-1].map { |x| show(x, depth + 1) }.join(" ") + ")"
      when Str then "'" + v.b.pack("C*") + "'"
      when Tbl then "<#{v.id}>"
      when Flo then v.v.to_s
      when Inst then v.equal?(@EMPTY) ? "false" : "<a #{v.klass&.id}>"
      else v.inspect
      end
    end
  end
end
