# ucode.rb — Alto のエミュレータータスクを「マイクロコードの段」で動かす（Contralto2 の CPU を書き写したもの）
#
#   Parts of this file are a Ruby translation of Contralto2 (https://github.com/jdersch/Contralto2):
#     Copyright (c) 2016-2020 Living Computers: Museum+Labs
#     Copyright (c) 2016-2024 Josh Dersch
#   used under the BSD 3-Clause License (the full text is in LICENSE).
#
#   ふだんの Nova 命令は alto.rb の Nova の段で速く動かし、RAM に載ったマイクロコード（RAMLOAD した NLRGCODE など）
#   にしかない命令に出会ったときだけ、ここでマイクロ命令を一つずつ実行する。START（次の Nova 命令を取りに行く所）
#   に戻ってきたら、レジスタを Nova の段へ返す。
#   ほかのタスク（ディスク・表示など）は今までどおり alto.rb の装置の働きで動かす（ここでは走らせない）。
#
#   写したのは Contralto2 の Task.cs（共通の実行）、EmulatorTask.cs（エミュレーター固有の機能）、ALU.cs、Shifter.cs、
#   MemoryBus.cs（Alto I のメモリの拍）、ConstantMemory.cs（定数 ROM と ACSOURCE PROM の読み方）。
#   Alto II XM のモード（alto.xm? が真）では、Alto II の 2K の ROM と定数 ROM、Alto II のメモリの拍
#   （3 拍目に読み、MD<- は 3・4 拍目）、XMAR（MAR<- と MD<- を同じ命令に書くと別のバンクを指す）、
#   2K ROM の機械の SWMODE（ROM0・ROM1・RAM0 の切り替え）を使う。
#   3K RAM の機械（alto.three_k? が真。Smalltalk-80 の fillRam が要る）では、制御 RAM が 3 バンク（RAM0-2）、
#   SWMODE は Contralto の ThreeKRam の切り替え、S レジスタは 8 バンク（ESRB<- で選ぶ）になる。
require_relative "urom"

class UCode
  M = 0xFFFF
  # 生の 32 ビット → 各欄（Contralto2 の MapRAMWord を当ててから MicroInstruction と同じ切り出し）。
  #   解いた命令は 1 つの Integer に詰める（Spinel で型が決まり、箱入りの遅い道を通らない）:
  #   0-4 RSEL, 5-8 ALUF, 9-11 BS, 12-15 F1, 16-19 F2, 20 LoadT, 21 LoadL, 22-31 NEXT,
  #   32 定数を使う, 33 BS>=4, 34-35 メモリの操作（MOP_*）, 36 T に ALU の値, 37 シフターが要る, 40-55 定数
  MOP_MAR = 1; MOP_READ = 2; MOP_STORE = 3
  NO_STOPS = []                     # 呼ぶたびに配列を作らないための定数
  ROM_START = [0o20]


  # @rbs @r: Array[Integer]
  # @rbs @s: Array[Integer]
  # @rbs @rom_raw: Array[Integer]
  # @rbs @t: Integer
  # @rbs @l: Integer
  # @rbs @m: Integer
  # @rbs @ir: Integer
  # @rbs @carry: Integer
  # @rbs @skip: Integer
  # @rbs @aluc0: Integer
  # @rbs @rmr: Integer
  # @rbs @mcycle: Integer
  # @rbs @mar: Integer
  # @rbs @mdlow: Integer
  # @rbs @mdhigh: Integer
  # @rbs @ram_addr: Integer
  # @rbs @mpc: Integer
  # @rbs @next_mod: Integer
  # @rbs @mem_active: bool
  # @rbs @first: bool
  # @rbs @ram_select: bool
  # @rbs @low_half: bool
  # @rbs @load_s: bool
  # @rbs @alto2: bool
  # @rbs @three_k: bool
  # @rbs @suspended: bool
  # @rbs @rb: Integer
  # @rbs @xmar: bool
  # @rbs @reset: bool
  # @rbs @const: Array[Integer]
  # @rbs @rom: Array[Integer]
  # @rbs @ram_dec: Array[Integer]

  attr_reader :r, :s
  attr_accessor :rmr, :trace

  #: (Integer) -> void
  def r4_or(bits)
    @r[4] |= bits
  end

  def initialize(alto)
    @alto = alto
    @alto2 = alto.xm?
    @three_k = alto.three_k?
    @rb = 0
    @const = @alto2 ? UCode.const_rom2 : UCode.const_rom
    @rom_raw = @alto2 ? URom.load_ucode2 : URom.load_ucode
    @rom = @rom_raw.map { |w| decode(w) }
    @ram_dec = Array.new(4096, -1)
    @r = Array.new(32, 0); @s = Array.new(256, 0)        # S: 8 バンク × 32（3K RAM の機械だけが 1-7 を使う）
    @t = @l = @m = @ir = 0
    @carry = 0; @skip = 0; @aluc0 = 0
    @rmr = 0xFFFF
    @mem_active = false; @mcycle = 0; @mar = 0; @mdlow = @mdhigh = 0; @first = false
    @ram_select = true; @low_half = true; @ram_addr = 0
    @xmar = false
    @reset = false
  end

  # ---------- 定数 ROM と ACSOURCE PROM（Contralto2 の ConstantMemory.cs） ----------
  def self.bitrev4(d) = (0..3).sum { |i| (d >> i) & 1 == 1 ? 1 << (3 - i) : 0 }
  CONST_AMAP = [7, 2, 1, 0, 3, 4, 5, 6].freeze
  def self.const_rom
    @const_rom ||= begin
      c = Array.new(256, 0)
      %w[C0_23.BIN C1_23.BIN C2_23.BIN C3_23.BIN].each_with_index do |fn, k|
        data = File.binread(URom.path("AltoI/" + fn)).bytes
        256.times do |i|
          ma = (0..7).sum { |b| (i >> b) & 1 == 1 ? 1 << CONST_AMAP[b] : 0 }
          c[i] |= (bitrev4((~data[ma]) & 0xff) & 0xf) << (12 - 4 * k)
        end
      end
      c.map { |v| (~v) & M }
    end
  end
  # Alto II の定数 ROM（データを反転しない。Contralto2 の LoadConstants(..., false)）
  def self.const_rom2
    @const_rom2 ||= begin
      c = Array.new(256, 0)
      %w[C0 C1 C2 C3].each_with_index do |fn, k|
        data = File.binread(URom.path("AltoII/" + fn)).bytes
        256.times do |i|
          ma = (0..7).sum { |b| (i >> b) & 1 == 1 ? 1 << CONST_AMAP[b] : 0 }
          c[i] |= (bitrev4(data[ma] & 0xff) & 0xf) << (12 - 4 * k)
        end
      end
      c.map { |v| (~v) & M }
    end
  end
  def self.acsource
    @acsource ||= begin
      data = File.binread(URom.path("ACSOURCE.NEW")).bytes
      (0...256).map do |i|
        rev = (0..7).sum { |b| (i >> b) & 1 == 1 ? 1 << (7 - b) : 0 }
        (~bitrev4(data[(~rev) & 0xff])) & 0xf
      end
    end
  end

  #: (Integer) -> Integer
  def decode(raw)
    w = raw ^ 0x00088400
    rsel = w >> 27; aluf = (w >> 23) & 15; bs = (w >> 20) & 7; f1 = (w >> 16) & 15; f2 = (w >> 12) & 15
    loadt = (w >> 11) & 1; loadl = (w >> 10) & 1; nxt = w & 0o1777
    const_access = f1 == 7 || f2 == 7
    cst = @const[(rsel << 3) | bs]
    mop = if f1 == 1 then MOP_MAR
          elsif bs == 5 && !const_access then MOP_READ
          elsif f2 == 6 then MOP_STORE
          else 0
          end
    t_from_alu = [0, 2, 5, 6, 10, 11, 12].include?(aluf)
    need_shift = f2 == 10 || f2 == 2 || f2 == 3          # DNS<-（エミュレーター）、SH<0、SH=0
    rsel | (aluf << 5) | (bs << 9) | (f1 << 12) | (f2 << 16) | (loadt << 20) | (loadl << 21) | (nxt << 22) |
      ((const_access ? 1 : 0) << 32) | ((bs >= 4 ? 1 : 0) << 33) | (mop << 34) |
      ((t_from_alu ? 1 : 0) << 36) | ((need_shift ? 1 : 0) << 37) | (cst << 40)
  end

  # RAM の中の START（MAR<-PC+SKIP を T にも取る命令）を探す。NLRGCODE では 37 と 751
  def self.find_starts(cram)
    (0...1024).select do |a|
      w = cram[a] ^ 0x00088400
      (w >> 27) == 6 && ((w >> 23) & 15) == 11 && ((w >> 16) & 15) == 1 && (w >> 11) & 1 == 1
    end
  end

  # .snap に入れるのはレジスタだけ（デコード済みの表は読み戻すときに作り直す）
  KEEP = %i[@r @s @t @l @m @ir @carry @skip @aluc0 @rmr @mem_active @mcycle @mar @mdlow @mdhigh @first
            @ram_select @low_half @ram_addr @rb].freeze
  def marshal_dump = KEEP.to_h { |k| [k, instance_variable_get(k)] }
  attr_writer :alto
  def marshal_load(h)
    h.each { |k, v| instance_variable_set(k, v) }
    @alto2 = false
    @const = UCode.const_rom
    @rom_raw = URom.load_ucode
    @rom = @rom_raw.map { |w| decode(w) }
    @ram_dec = Array.new(4096, -1)
    @three_k = false
    @rb ||= 0
    @s = @s + Array.new(256 - @s.size, 0) if @s.size < 256
  end

  #: (Integer) -> Integer
  def ram_inst(a)
    v = @ram_dec[a]
    if v < 0
      v = decode(@alto.cram[a]); @ram_dec[a] = v
    end
    v
  end
  #: (Integer) -> void
  def invalidate_ram(a) = @ram_dec[a] = -1

  # ---------- メモリ（Alto I の拍: MAR<- の後、4 拍目に下の語、5 拍目に MAR|1 の語、7 拍目で終わり） ----------
  #   Alto II: 3 拍目に下の語、4 拍目に MAR^1 の語、6 拍目で終わり。読んだ値は終わった後も残り、<-MD のたびに上下が替わる
  #: () -> void
  def mem_clock
    @mcycle += 1
    return unless @mem_active
    if @alto2
      case @mcycle
      when 3 then @mdlow = @alto.mrd(@mar, @xmar)
      when 4 then @mdhigh = @alto.mrd(@mar ^ 1, @xmar)
      when 6 then @mem_active = false
      end
    else
      case @mcycle
      when 4 then @mdlow = @alto.rd(@mar)
      when 5 then @mdhigh = @alto.rd(@mar | 1)
      when 7 then @mem_active = false
      end
    end
  end

  #: (Integer) -> bool
  def mem_ready(op)
    return true unless @mem_active
    return false if op == MOP_MAR
    return @mcycle > 2 if @alto2 && op == MOP_STORE
    @mcycle > 4
  end

  def read_md
    if @alto2
      raise "ReadMD at memory cycle #{@mcycle}" if @mem_active && @mcycle < 5
      v = @first ? @mdhigh : @mdlow
      @first = !@first
      return v
    end
    return M unless @mem_active
    case @mcycle
    when 5 then @mdlow
    when 6 then @mdhigh
    else raise "ReadMD at memory cycle #{@mcycle}"
    end
  end

  #: (Integer) -> void
  def load_md(v)
    return unless @mem_active
    if @alto2
      case @mcycle
      when 3 then @alto.mwr(@mar, v, @xmar); @first = !@first
      when 4 then @alto.mwr(@first ? @mar ^ 1 : @mar, v, @xmar); @first = !@first
      when 5 then nil
      else raise "LoadMD at memory cycle #{@mcycle}"
      end
      return
    end
    case @mcycle
    when 5 then @alto.wr(@mar, v); @first = !@first
    when 6 then @alto.wr(@mar | 1, v); @first = !@first
    else raise "LoadMD at memory cycle #{@mcycle}"
    end
  end

  # ---------- Nova の段との受け渡し ----------
  # AC0-3 は R3-R0、PC は R6、NWW は R4
  def from_nova
    a = @alto
    @r[3], @r[2], @r[1], @r[0] = a.ac
    @r[6] = a.pc; @r[4] = a.nww; @r[0o37] = a.r37
    @carry = a.carry; @skip = 0
    @next_mod = 0; @swmode_pend = @rdram_pend = @wrtram_pend = false
  end

  def to_nova
    a = @alto
    a.ac[0], a.ac[1], a.ac[2], a.ac[3] = @r[3], @r[2], @r[1], @r[0]
    a.pc = (@r[6] + @skip) & M
    a.nww = @r[4]; a.r37 = @r[0o37]
    a.carry = @carry
  end

  # START から始め、START（同じ bank）に戻るまで走らせる。途中で 832 拍ごとに装置の時間を進め、
  #   戻り値はまだ時間に直していない拍数
  #   bank: :ram / :rom、start: START の番地
  #   STARTF でソフトウェア起動したら reset? が真になる
  def run_instruction(bank, start, limit: 5_000_000, stops: [start], stop_bank: bank, ir: -1, ram_stops: NO_STOPS)
    @reset = false
    from_nova
    @ir = ir if ir >= 0
    @bank = bank; @mpc = start
    @stops = stops; @stop_bank = stop_bank; @ram_stops = ram_stops; @limit = limit
    @total = 0
    run_loop(true)
  end

  # 3K RAM の機械（Smalltalk-80）では、マイクロコードが START に戻らないまま長く走る。SLICE 拍ごとに
  #   いったん呼び出し側（窓の更新など）へ戻り、suspended? が真のあいだ resume で続きを走らせる
  SLICE = 200_000
  def suspended? = @suspended == true
  def resume = run_loop(false)

  def run_loop(first)
    @suspended = false
    @alto.uc_live = true
    cycles = 0
    timed = 0                                  # 途中で進めた時間（拍）
    due = @alto.cycles_to_tick                 # 次に装置の時間が進む拍（Alto#ucode_time）
    stops = @stops; stop_bank = @stop_bank; ram_stops = @ram_stops; limit = @limit
    loop do
      if @three_k && cycles >= SLICE && !first
        @suspended = true
        @alto.uc_live = false
        return cycles - timed
      end
      break if !first && ((@bank == stop_bank && stops.include?(@mpc)) || (@bank == :ram && ram_stops.include?(@mpc)))
      inst = case @bank
             when :ram then ram_inst(@mpc)
             when :ram1 then ram_inst(1024 + @mpc)
             when :ram2 then ram_inst(2048 + @mpc)
             when :rom1 then @rom[1024 + @mpc]
             else @rom[@mpc]
             end
      mem_clock
      cycles += 1
      if cycles == due                         # 装置の時間が進む時刻になった（短い実行が続いても、時刻は通しで数える）
        @r[0o37] = @alto.ucode_time(@r[0o37], (due - timed) / 13)
        timed = due
        due += 832
      end
      raise "Microcode did not return to START within #{limit} cycles" if !@three_k && cycles > limit
      mop = (inst >> 34) & 3
      if mop != 0 && !mem_ready(mop)
        next                                   # メモリ待ち（この拍は何もしない）
      end
      if @trace
        $stderr.puts format("%s %04o c%d t=%06o l=%06o r3=%06o r6=%06o ir=%06o  %s", @bank, @mpc, @mcycle, @t, @l, @r[3], @r[6], @ir, UDis.dis(ram_bank?(@bank) ? @alto.cram[ram_base(@bank) + @mpc] : @rom_raw[(@bank == :rom1 ? 1024 : 0) + @mpc]))
      end
      r = exec(inst)
      first = false
      if r != 0
        @reset = true
        @alto.uc_live = false
        return cycles - timed
      end
    end
    @alto.uc_live = false
    to_nova
    cycles - timed                             # まだ時間に直していない拍（呼び出し側が account する）
  end

  # 直前の run_instruction が STARTF でソフトウェア起動したか
  def reset? = @reset == true

  #   戻り値: 0 = ふつう、1 = STARTF でソフトウェア起動
  #: (Integer) -> Integer
  def exec(i)
    irsel = i & 31; aluf = (i >> 5) & 15; bs = (i >> 9) & 7; f1 = (i >> 12) & 15; f2 = (i >> 16) & 15
    swmode = false
    load_r = false; @load_s = false
    shop = nil; shmod = nil; dns_carry = 0
    nm = @next_mod; @next_mod = 0
    rsel = irsel
    soft_reset = false

    # F2 の早い段: R の選び方を IR で変える
    case f2
    when 14 then rsel = (rsel & ~3) | (((@ir & 0x6000) >> 13) ^ 3)            # ACSOURCE
    when 11, 10 then rsel = (rsel & ~3) | (((@ir & 0x1800) >> 11) ^ 3)        # ACDEST, DNS<-
    end

    # バスの元
    bus = if (i >> 32) & 1 == 1
            (i >> 40) & 0xFFFF
          else
            case bs
            when 0 then @r[rsel]
            when 1 then load_r = true; 0
            when 2 then M
            when 3 then rsel_s = irsel; rsel_s != 0 ? @s[(@rb << 5) | rsel_s] : @m   # ReadS（Alto I に S はない: M）
            when 4 then @load_s = true; M
            when 5 then read_md
            when 6 then 0xFFF0                                                # マウスの差分（装置側で 424/425 を書くので 0）
            when 7
              d = @ir & 0xFF
              d |= 0xFF00 if (@ir & 0x300) != 0 && (@ir & 0x80) != 0
              d
            end
          end
    bus &= (i >> 40) & 0xFFFF if (i >> 33) & 1 == 1
    if @rdram_pend
      bus &= ram_read_half; @rdram_pend = false
    end
    bus &= 0xFF00 if f1 == 14                                               # RSNF（Ethernet の番地 0）

    # ALU
    c = 0
    alu = case aluf
          when 0 then bus
          when 1 then @t
          when 2 then bus | @t
          when 3, 12 then bus & @t
          when 4 then bus ^ @t
          when 5 then v = bus + 1; c = v > M ? 1 : 0; v & M
          when 6 then v = bus - 1; c = v < 0 ? 0 : 1; v & M
          when 7 then v = bus + @t; c = v > M ? 1 : 0; v & M
          when 8 then v = bus - @t; c = v < 0 ? 0 : 1; v & M
          when 9 then v = bus - @t - 1; c = v < 0 ? 0 : 1; v & M
          when 10 then v = bus + @t + 1; c = v > M ? 1 : 0; v & M
          when 11 then v = bus + @skip; c = v > M ? 1 : 0; v & M
          when 13 then bus & ~@t & M
          else raise "Undefined ALU function #{aluf}"
          end

    if @wrtram_pend
      if @ram_select
        @alto.cram[@ram_addr] = (@m << 16) | alu
        invalidate_ram(@ram_addr)
      end
      @wrtram_pend = false
    end
    if @swmode_pend
      @swmode_pend = false; swmode = true
    end

    # F1
    case f1
    when 0, 2, 7 then nil                                                     # 無し / TASK（ほかのタスクは走らせない）/ 定数
    when 1
      raise "MAR<- during active memory cycle" if @mem_active
      @mem_active = true; @first = false; @mar = alu; @mcycle = 1
      @xmar = @alto2 && f2 == 6                                             # XMAR（Alto II: 別のバンク）
    when 3 then raise "BLOCK in the emulator task"
    when 4 then shop = :l
    when 5 then shop = :r
    when 6 then shop = :cy
    when 8 then @swmode_pend = true                                           # SWMODE（次の命令の後で bank が替わる）
    when 9 then @wrtram_pend = true
    when 10 then @rdram_pend = true
    when 11 then @rmr = bus                                                   # RMR<-
    when 13 then @rb = @three_k ? (bus & 0xE) >> 1 : 0                         # ESRB<-（3K RAM の機械だけ。ほかは 0 のまま）
    when 14 then nil                                                          # RSNF（上でバスに当てた）
    when 15                                                                   # STARTF
      if (bus & 0x8000) != 0 then soft_reset = true
      end
    else raise "Unsupported F1 #{f1}"
    end

    # F2
    case f2
    when 0, 2, 3, 7 then nil
    when 1 then @next_mod |= 1 if bus.zero?
    when 4 then @next_mod |= bus & 0o1777
    when 5 then @next_mod |= @aluc0
    when 6 then load_md(bus) unless @alto2 && f1 == 1                      # XMAR のときは MD<- しない
    when 8 then @next_mod |= bus & 1                                          # BUSODD
    when 9 then shmod = :magic                                                # MAGIC
    when 10                                                                   # DNS<-
      load_r = (@ir & 0x0008).zero?
      cy = case (@ir & 0x30) >> 4
           when 0 then @carry
           when 1 then 0
           when 2 then 1
           else @carry ^ 1
           end
      cy ^= 1 if [1, 3, 4, 5, 6].include?((@ir & 0x700) >> 8) && @aluc0 != 0
      shmod = :dns; dns_carry = cy
    when 11 then nil                                                          # ACDEST（R の選び方だけ）
    when 12                                                                   # IR<-
      @ir = bus
      @next_mod |= ((bus & 0x8000) >> 12) | ((bus & 0x0700) >> 8)
      @skip = 0
    when 13                                                                   # IDISP
      @next_mod |= (@ir & 0x8000) != 0 ? 3 - ((@ir & 0xC0) >> 6) : UCode.acsource[((@ir & 0x7F00) >> 8) + 0x80]
    when 14                                                                   # ACSOURCE
      @next_mod |= (@ir & 0x8000) != 0 ? 3 - ((@ir & 0xC0) >> 6) : UCode.acsource[(@ir & 0x7F00) >> 8]
    when 15 then raise "Unsupported F2 17"
    end

    # シフター（L は命令の始めの値）
    shout = @l
    if load_r || (i >> 37) & 1 == 1
      if shop
        inp = @l
        case shop
        when :l
          shout = (inp << 1) & M
          if shmod == :magic then shout |= (@t & 0x8000) >> 15
          elsif shmod == :dns then shout |= dns_carry; dns_carry = (inp & 0x8000) >> 15
          end
        when :r
          shout = inp >> 1
          if shmod == :magic then shout |= (@t & 1) << 15
          elsif shmod == :dns then shout |= dns_carry << 15; dns_carry = inp & 1
          end
        when :cy
          shout = ((inp & 0xFF00) >> 8) | ((inp & 0xFF) << 8)
        end
      end
    end
    case f2
    when 2 then @next_mod |= 1 if shout >= 0x8000
    when 3 then @next_mod |= 1 if shout.zero?
    end

    @r[rsel] = shout if load_r
    @s[(@rb << 5) | irsel] = @m if @load_s
    if (i >> 20) & 1 == 1
      @t = (i >> 36) & 1 == 1 ? alu : bus
      @ram_select = (alu & 0x0800).zero?; @low_half = (alu & 0x0400).zero?
      @ram_addr = (alu & 0x3FF) | (@three_k ? (alu & 0x3000) >> 2 : 0)      # 3K: 010000・020000 の桁が RAM のバンク
    end
    if (i >> 21) & 1 == 1
      @l = alu; @m = alu; @aluc0 = c
    end

    # F2 の遅い段（DNS<- のスキップと桁上がり）
    if f2 == 10
      @skip = case @ir & 7
              when 0 then 0
              when 1 then 1
              when 2 then dns_carry.zero? ? 1 : 0
              when 3 then dns_carry
              when 4 then shout.zero? ? 1 : 0
              when 5 then shout.zero? ? 0 : 1
              when 6 then shout.zero? || dns_carry.zero? ? 1 : 0
              else !shout.zero? && dns_carry != 0 ? 1 : 0
              end
      @carry = dns_carry if load_r
    end

    if swmode
      if @three_k                                                             # 3K RAM の機械（Contralto の ThreeKRam）
        nx = ((i >> 22) & 0o1777) | nm
        b7 = (nx & 0x80) != 0
        @bank = if (nx & 0x100).zero?
                  case @bank
                  when :rom then b7 ? :ram2 : :ram
                  when :ram2 then b7 ? :ram1 : :rom
                  else b7 ? :ram2 : :rom
                  end
                else
                  case @bank
                  when :rom then b7 ? :ram : :ram1
                  when :ram then :ram1
                  else :ram
                  end
                end
      elsif @alto2                                                               # 2K ROM の機械（Contralto2 の TwoKRom）
        hi = ((((i >> 22) & 0o1777) | nm) & 0x100) != 0
        @bank = case @bank
                when :rom then hi ? :rom1 : :ram
                when :rom1 then hi ? :ram : :rom
                else hi ? :rom1 : :rom
                end
      else
        @bank = @bank == :rom ? :ram : :rom
      end
    end
    if soft_reset
      to_nova
      return 1
    end
    @mpc = ((i >> 22) & 0o1777) | nm
    0
  end

  def ram_bank?(b) = b == :ram || b == :ram1 || b == :ram2
  def ram_base(b) = b == :ram1 ? 1024 : (b == :ram2 ? 2048 : 0)

  def ram_read_half
    return 0 unless @ram_select
    w = @alto.cram[@ram_addr]
    @low_half ? (w & M) : (w >> 16)
  end
end
