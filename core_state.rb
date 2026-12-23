# core_state.rb — 状態ファイル（.state）の読み書き。CRuby 版と Spinel 版で共通
#   NAME.state      数の行（mem・レジスタ・装置・マイクロコードの段）。テキストなので版に依らない
#   NAME.state.dsk  その時点のディスク（ContrAlto 形式）
#   .snap（Marshal 形式）は CRuby でしか読めないので、CRuby から Spinel 版へ渡すときはこちらを使う

class UCode
  #: () -> Array[Integer]
  def dump_regs
    [@t, @l, @m, @ir, @carry, @skip, @aluc0, @rmr, @mcycle, @mar, @mdlow, @mdhigh, @ram_addr,
     @mem_active ? 1 : 0, @first ? 1 : 0, @ram_select ? 1 : 0, @low_half ? 1 : 0]
  end

  BANKS = [:rom, :rom1, :ram, :ram1, :ram2].freeze
  # 3K RAM の機械: 区切りで止まっているマイクロコードの続き（バンク・番地・止まる所・保留中の F1）
  #: () -> Array[Integer]
  def dump_run
    [@rb || 0, BANKS.index(@bank || :rom) || 0, @mpc || 0, @suspended ? 1 : 0, BANKS.index(@stop_bank || :rom) || 0,
     @next_mod || 0, @swmode_pend ? 1 : 0, @rdram_pend ? 1 : 0, @wrtram_pend ? 1 : 0, @xmar ? 1 : 0,
     @limit || 5_000_000, (@stops || []).size] + (@stops || []) + [(@ram_stops || []).size] + (@ram_stops || [])
  end

  def load_run(v)
    @rb = v[0]; @bank = BANKS[v[1]]; @mpc = v[2]; @suspended = v[3] == 1; @stop_bank = BANKS[v[4]]
    @next_mod = v[5]; @swmode_pend = v[6] == 1; @rdram_pend = v[7] == 1; @wrtram_pend = v[8] == 1; @xmar = v[9] == 1
    @limit = v[10]
    n = v[11]; @stops = v[12, n]
    m = v[12 + n]; @ram_stops = v[13 + n, m]
  end

  def load_regs(r, s, g)
    32.times { |i| @r[i] = r[i] }
    s.size.times { |i| @s[i] = s[i] }
    @t, @l, @m, @ir, @carry, @skip, @aluc0, @rmr, @mcycle, @mar, @mdlow, @mdhigh, @ram_addr = g[0], g[1], g[2], g[3], g[4], g[5], g[6], g[7], g[8], g[9], g[10], g[11], g[12]
    @mem_active = g[13] == 1; @first = g[14] == 1; @ram_select = g[15] == 1; @low_half = g[16] == 1
  end
end

class Alto
  def self.state_line(key, vals)
    key + " " + vals.map { |v| v.to_s }.join(" ")
  end

  # 状態を NAME.state と NAME.state.dsk に書く
  def save_core(path)
    b = @ram_mode ? 1 : 0
    lines = []
    lines << Alto.state_line("mem", @mem)
    lines << Alto.state_line("ac", @ac)
    lines << Alto.state_line("cpu", [@pc, @carry, @nww, @r37, @mouse_buttons, @keyset || 0, @steps,
                                     @tick_disk, @tick_field, @field, @sector || 0, @fields || 0, b])
    lines << Alto.state_line("keys", @keys)
    dk = @dk
    lines << (dk ? Alto.state_line("dk", [dk[0], dk[1][0], dk[1][1] ? 1 : 0]) : "dk")
    lines << Alto.state_line("cram", cram)
    lines << Alto.state_line("starts", @ram_starts || [])
    lines << "threek" if @three_k
    if xm?
      lines << Alto.state_line("xm", @bankreg)
      lines << Alto.state_line("bank1", @banks[1])
      lines << Alto.state_line("bank2", @banks[2])
      lines << Alto.state_line("bank3", @banks[3])
    end
    if @uc
      lines << Alto.state_line("ur", @uc.r)
      lines << Alto.state_line("us", @uc.s)
      lines << Alto.state_line("ureg", @uc.dump_regs)
      lines << Alto.state_line("urun", @uc.dump_run) if @three_k
    end
    File.write(path, lines.join("\n") + "\n")
    @disk.save_copy(path + ".dsk")
  end

  # NAME.state と NAME.state.dsk から作る
  def self.from_core(path)
    a = Alto.new(DiabloImage.new(path + ".dsk"))
    a.load_core(path)
    a
  end

  def load_core(path)
    lines = {}
    File.read(path).split("\n").each do |ln|
      parts = ln.split(" ")
      next if parts.empty?
      key = parts.shift
      lines[key] = parts.map { |x| x.to_i }
    end
    m = lines["mem"]; 65536.times { |i| @mem[i] = m[i] }
    enable_three_k if lines["threek"]                      # 3K RAM の機械（Smalltalk-80）
    if (x = lines["xm"])                                   # Alto II XM（バンクのレジスタと 1〜3 のバンク）
      enable_xm unless xm?
      16.times { |i| @bankreg[i] = x[i] }
      set_bank(0, @bankreg[0])
      3.times do |k|
        bk = lines["bank#{k + 1}"]
        65536.times { |i| @banks[k + 1][i] = bk[i].to_i } if bk
      end
    end
    4.times { |i| @ac[i] = lines["ac"][i]; @keys[i] = lines["keys"][i] }
    c = lines["cpu"]
    @pc, @carry, @nww, @r37, @mouse_buttons, @keyset, @steps = c[0], c[1], c[2], c[3], c[4], c[5], c[6]
    @tick_disk, @tick_field, @field, @sector, @fields = c[7], c[8], c[9], c[10], c[11]
    @ram_mode = c[12] == 1
    d = lines["dk"] || []
    @dk = d.empty? ? nil : [d[0], [d[1], d[2] == 1]]
    cr = lines["cram"]; cr.size.times { |i| cram[i] = cr[i] }
    @ram_starts = lines["starts"] || []
    if lines["ur"]
      ucode.load_regs(lines["ur"], lines["us"], lines["ureg"])
      ucode.load_run(lines["urun"]) if lines["urun"]
    end
  end

  def mem_sum
    s = 0
    65536.times { |i| s = (s * 31 + @mem[i]) & 0xFFFFFFFF }
    if xm?                                                 # XM なら 1〜3 のバンクも
      3.times { |k| b = @banks[k + 1]; 65536.times { |i| s = (s * 31 + b[i]) & 0xFFFFFFFF } }
    end
    s
  end
end

class DiabloImage
  # 汚れの印を変えずに別名で書き出す（状態ファイルに添えるディスク）
  def save_copy(path)
    out = @secs.flat_map { |h, l, d| [0] + h + l + d }
    File.binwrite(path, out.pack("v*"))
  end
end
