# st72_io.rb — junta 以後の入出力を評価器に足す（画面・dispframe・矩形・亀・キーボード・マウス・ファイル）
#
#   画面        512×684（SMALL.PARMS の DWIDE=32 語、DHITE=684）。AltoBitmap に描き、窓（SDLView）か PNG に出す
#   CODE 31     junta: 頂上へ戻り、画面を用意して消し、入出力を Smalltalk 側に切り替える（ALTINIT.SR JUNTAC/ALDIS）
#   CODE 38     expand: Ruby では何もしない（記憶域は足りている）
#   CODE 51     dispframe（DSPCH.SR）。0 追加 1 clear 2 scroll 3 show 4 fclear 5 wclear 6 mfindt 7 mfindc 8 mfindw
#               ※ 走査変換の機械語を写したものではなく、ALLDEFS の注記と DSPCH.SR の説明どおりに振る舞いを作り直したもの
#   CODE 52〜55 dclear dcomp dmove dmovec（CLEAR.SR・BLKMV.SR）。引数はメッセージから FETCH
#   CODE 21     亀の go goto turn（TURTL.SR）。位置は frame 相対、小数部は 1/65536、dir は度（270＝上）
#   CODE 20     junta 後は窓のキーの待ち行列から（TTY＝生のコード、kbck＝覗くだけ）
#   CODE 35     mouse（ALTINIT.SR MOUSEC）。0〜7 はボタン、8 は x、9 は y
#   CODE 26     mem の 0424/0425（マウス）、0430（時計）、177030（ボタン）
#   CODE 50     ファイル。ひとまず手元のフォルダのファイルで置き換える（読み出し中心）。Alto のディスク像は未対応
require_relative "st72_vm"
require_relative "alto_display"
require_relative "alto_text"
require_relative "st72_disp"

module ST72
  class VM
    RTC_TICK = 1024 * 38.08e-6                     # mem 0430（RTC）が 1 進む秒数（約 39ms）
    SCREEN_W = 512; SCREEN_H = 684
    DF = { winx: 0, winwd: 1, winy: 2, winht: 3, frmx: 4, frmwd: 5, frmy: 6, frmht: 7, last: 8, mark: 9,
           lstln: 10, charx: 11, chary: 12, reply: 13, justify: 14, buf: 15, font: 16, editor: 17 }
    attr_accessor :screen, :view, :hostdir, :default_font_bytes
    attr_reader :junta_done

    # ---------- 画面と窓 ----------
    def setup_screen
      @screen ||= AltoBitmap.new(SCREEN_W, SCREEN_H)
    end

    def refresh(force = false)
      return unless @view
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      return if !force && @last_refresh && now - @last_refresh < 0.03
      @last_refresh = now
      @view.poll
      raise Halt, "the window was closed" if @view.quit?
      capture_flush
      @view.present
    end

    alias run_without_io run
    def run(limit = Float::INFINITY)
      lbl = :EL1
      while lbl
        @steps += 1
        raise Halt, "step limit" if @steps > limit
        refresh if @junta_done && (@steps & 0x3FF).zero?
        @esc_pending = true if @esc_at && @steps == @esc_at          # 試験用: ESCAT 歩目で ESC
        lbl = :KBINT if lbl == :EL1 && @junta_done && esc_pressed?
        begin
          lbl = send(lbl)
        rescue STError, NotImplementedError, StandardError => e
          raise unless @junta_done
          raise if e.is_a?(Halt) || e.is_a?(Interrupt)
          unless e.is_a?(STError) || e.is_a?(NotImplementedError)
            # Ruby 側の不具合: 落とさずに Smalltalk のエラーとして見せ、詳しくは端末へ
            $stderr.puts "Internal Ruby error: #{e.class}: #{e.message}"
            $stderr.puts e.backtrace.first(6).map { |l| "  " + l }
            e = STError.new("Ruby internal error: #{e.class}")
          end
          if ENV["DEBUGERR"]
            $stderr.puts "QERR: #{e.message}"
            a = @SELF; 6.times { break unless a; $stderr.puts "  #{a.clas&.id} pc=#{a.pc} #{show(a.code)[0, 120]}"; a = a.retn }
          end
          lbl = qerr(e.is_a?(NotImplementedError) ? "Not implemented in Ruby: #{e.message}" : e.message)
        end
      end
    end

    # ---------- ESC（ALTINIT.SR の SETKBI と KBINTC） ----------
    #   ESC は待ち行列に入らず、評価器に罠を仕掛ける。次に EVAL へ来たとき（とキー入力待ちのとき）罠が働き、
    #   頂上まで戻って USER の DO を最初からやり直す（USRX）。Ctrl+Shift+ESC も同じに扱う。
    attr_writer :esc_at
    def esc_pressed?
      hit = @esc_pending || @view&.take_interrupt
      @esc_pending = false
      hit
    end
    def KBINT
      nil while sretn
      refresh(true)
      :USRX
    end

    # ---------- QERR（FUNCS.SR）: Smalltalk の error を呼ぶ ----------
    #   文言は BCPL 文字列として実メモリの代わりに置き、その番地を mem 0102 に入れる（error が mem で読む）
    ERRMSG_AT = 0o170000
    def qerr(msg)
      msg = msg.sub(/\s*\(.*\)\z/m, "").sub(/: .*\z/m, ".")   # 原典の文言だけにする（Ruby 側で足した詳細は落とす）
      msg = msg.b[0, 200]
      bs = [msg.bytesize] + msg.bytes
      bs << 0 if bs.size.odd?
      bs.each_slice(2).with_index { |(h, l), i| core[ERRMSG_AT + i] = (h << 8) | l }
      core[0o102] = ERRMSG_AT
      @TOKEN = atom(0o3407)                     # error
      @GLOBX = @MESSX = @SELF
      @SELF.mode = :QERR_RET
      :EFIND
    end
    def QERR_RET
      nil while sretn
      :EL1
    end

    # ---------- CODE 31 junta / CODE 38 expand ----------
    def code31
      nil while sretn                      # ALDIS: 頂上まで戻る
      setup_screen.clear
      @junta_done = true
      refresh(true)
      :EL1
    end
    def code38 = :EL1

    # ---------- フォント ----------
    def font_for(df)
      s = df.f[DF[:font]]
      s = df.klass ? class_var(df.klass, "defont") : nil if s.nil?
      if s.is_a?(Str) && s.len > 100
        (@fonts ||= {})[s.object_id] ||= AlFont.new(s.b.pack("C*"))
      else
        @fallback_font ||= AlFont.new(@default_font_bytes)
      end
    end

    def class_var(tbl, name)
      (0..tbl.mask).each do |i|
        n = tbl.names[i]
        return tbl.vals[i] if n && (n & FMASK).zero? && @atoms.name(n & MXATM) == name
      end
      nil
    end

    # ---------- 矩形（画面座標、窓との交わりで切る） ----------
    def clip(x, w, y, h)
      x0 = [x, 0].max; y0 = [y, 0].max
      x1 = [x + w, SCREEN_W].min; y1 = [y + h, SCREEN_H].min
      x1 > x0 && y1 > y0 ? [x0, x1 - x0, y0, y1 - y0] : nil
    end

    def rect_fill(x, w, y, h, pattern = 0)
      r = clip(x, w, y, h) or return
      x, w, y, h = r
      setup_screen.fill_pattern(x, y, w, h, pattern)
    end

    def rect_comp(x, w, y, h)
      r = clip(x, w, y, h) or return
      x, w, y, h = r
      bm = setup_screen
      (y...(y + h)).each { |yy| (x...(x + w)).each { |xx| bm.plot(xx, yy, :xor) } }
    end

    # mode 0: 置き換え / 1: 重ねる（OR）。画面の外は捨てる
    def rect_move(sx, w, sy, h, dx, dy, mode = 0)
      bm = setup_screen
      c0 = [0, -sx, -dx].max; c1 = [w, SCREEN_W - sx, SCREEN_W - dx].min
      return if c1 <= c0
      n = c1 - c0
      rows = (0...h).filter_map { |r| [r, bm.get_bits(sx + c0, sy + r, n)] if sy + r >= 0 && sy + r < SCREEN_H && dy + r >= 0 && dy + r < SCREEN_H }
      rows.each { |r, v| bm.put_bits(dx + c0, dy + r, n, v, mode.zero? ? :store : :or) }
    end

    def fetch_ints(n, ret)
      @fetch_args = []; @fetch_n = n; @fetch_ret = ret
      @SELF.mode = :FETCH_INTS_NEXT
      :FETCH
    end
    def FETCH_INTS_NEXT
      @fetch_args << ival(@VALUE)
      if @fetch_args.size < @fetch_n
        @SELF.mode = :FETCH_INTS_NEXT
        return :FETCH
      end
      send(@fetch_ret, *@fetch_args)
    end

    def code52 = fetch_ints(5, :do_dclear)
    def do_dclear(x, w, y, h, v) = (rect_fill(x, w, y, h, v & 0xFFFF); :ERET)
    def code53 = fetch_ints(4, :do_dcomp)
    def do_dcomp(x, w, y, h) = (rect_comp(x, w, y, h); :ERET)
    def code54 = fetch_ints(7, :do_dmove)
    # BLKMV の MOVONLY: 負の x・y は「相手の矩形からのずれ」。dx<0 なら sx ← sx−dx、そのあと sx<0 なら dx ← dx−sx（y も同じ）
    def blt_deltas(sx, sy, dx, dy)
      sx -= dx if dx < 0
      dx -= sx if sx < 0
      sy -= dy if dy < 0
      dy -= sy if sy < 0
      [sx, sy, dx, dy]
    end
    def do_dmove(sx, w, sy, h, dx, dy, mode)
      sx, sy, dx, dy = blt_deltas(sx, sy, dx, dy)
      rect_move(sx, w, sy, h, dx, dy, mode)
      :ERET
    end
    def code55 = fetch_ints(7, :do_dmovec)
    def do_dmovec(sx, w, sy, h, dx, dy, mode)
      dsp_t[:sm] = [sx, w, sy, h, 0]; dsp_t[:dm] = [dx, w, dy, h, mode]   # 消す範囲は、ずれを直す前の表で（原典の COPY が先）
      sx, sy, dx, dy = blt_deltas(sx, sy, dx, dy)
      rect_move(sx, w, sy, h, dx, dy, mode)
      clrem(:sm, :dm)                                   # 移した先と重ならない元の部分を消す（CLREM）
      :ERET
    end

    # ---------- CODE 21 亀 ----------
    TF = { pen: 0, ink: 1, width: 2, dir: 3, x: 4, xf: 5, y: 6, yf: 7, frame: 8 }

    def code21
      return :EL1 if @SELF.inst.nil?
      ok, t = peek(q("."))
      return pasrt_inst if ok || t.nil?
      case name_of(t)
      when "go" then ampc; @SELF.mode = :TURTLE_GO; :FETCH
      when "turn" then ampc; @SELF.mode = :TURTLE_TURN; :FETCH
      when "goto" then ampc; fetch_ints(2, :turtle_goto)
      else :EL1
      end
    end

    def tf(t, k) = ival(t.f[TF[k]] || 0)
    def tfset(t, k, v) = t.f[TF[k]] = int16(v)

    def turtle_pos(t) = [tf(t, :x) + (tf(t, :xf) & 0xFFFF) / 65536.0, tf(t, :y) + (tf(t, :yf) & 0xFFFF) / 65536.0]

    def turtle_store(t, x, y)
      xi = x.floor; yi = y.floor
      tfset(t, :x, xi); tfset(t, :y, yi)
      t.f[TF[:xf]] = ((x - xi) * 65536).floor & 0xFFFF
      t.f[TF[:yf]] = ((y - yi) * 65536).floor & 0xFFFF
      t.f[TF[:xf]] -= 65536 if t.f[TF[:xf]] >= 32768
      t.f[TF[:yf]] -= 65536 if t.f[TF[:yf]] >= 32768
    end

    def turtle_line(t, x0, y0, x1, y1)
      return if tf(t, :pen).zero?
      fr = t.f[TF[:frame]]
      fx = fr ? dfget(fr, :frmx) : 0; fy = fr ? dfget(fr, :frmy) : 0
      area = fr ? clip(dfget(fr, :frmx), dfget(fr, :frmwd), dfget(fr, :frmy), dfget(fr, :frmht)) : [0, SCREEN_W, 0, SCREEN_H]
      return if area.nil?
      mode = { -3 => :or, -1 => :erase, -2 => :xor }[tf(t, :ink)] || :or
      w = [tf(t, :width), 1].max
      n = [(x1 - x0).abs, (y1 - y0).abs].max.ceil
      n = 1 if n.zero?
      bm = setup_screen
      seen = {}
      (0..n).each do |i|
        px = (x0 + (x1 - x0) * i / n).floor + fx
        py = (y0 + (y1 - y0) * i / n).floor + fy
        w.times do |a|
          w.times do |b|
            qx = px + a - w / 2; qy = py + b - w / 2
            next unless qx >= area[0] && qx < area[0] + area[1] && qy >= area[2] && qy < area[2] + area[3]
            next if mode == :xor && seen[[qx, qy]]
            seen[[qx, qy]] = true
            bm.plot(qx, qy, mode)
          end
        end
      end
    end

    def TURTLE_GO
      t = @SELF.inst; d = ival(@VALUE)
      x0, y0 = turtle_pos(t)
      a = tf(t, :dir) * Math::PI / 180
      x1 = x0 + d * Math.cos(a); y1 = y0 + d * Math.sin(a)
      turtle_line(t, x0, y0, x1, y1)
      turtle_store(t, x1, y1)
      sval(t); :ARET
    end

    def TURTLE_TURN
      t = @SELF.inst
      tfset(t, :dir, (tf(t, :dir) + ival(@VALUE)) % 360)
      sval(t); :ARET
    end

    def turtle_goto(x, y)
      t = @SELF.inst
      x0, y0 = turtle_pos(t)
      turtle_line(t, x0, y0, x, y)
      turtle_store(t, x.to_f, y.to_f)
      sval(t); :ARET
    end

    # ---------- CODE 20 / 35 / 26（junta 後） ----------
    alias code20_crutch code20
    def code20
      return code20_crutch unless @junta_done
      ok, = peek(q("_"))
      if ok
        @SELF.mode = :OUTPT2
        return :FETCH
      end
      if ival(@VALUE).zero?
        loop do
          refresh(true)
          if @view&.key_ready?
            sval(@view.next_key); return :ARET
          end
          expand_paste_marker
          if (k = @script_keys&.shift)
            sval(k); return :ARET
          end
          return :KBINT if esc_pressed?
          raise Halt, "waiting for a key (no window)" unless @view
          sleep 0.01
        end
      end
      @view&.poll
      expand_paste_marker
      if @view&.key_ready? then sval(@view.instance_variable_get(:@keys).first); :ARET
      elsif @script_keys && !@script_keys.empty? then sval(@script_keys.first); :ARET
      else rfalse
      end
    end
    attr_accessor :script_keys

    # ---------- 貼り付け: クリップボードの文字列を、打鍵として流し込む ----------
    #   文字列は AltoText で Alto の文字にし（改行は CR、Alto にない文字は ~）、
    #   その文字を出すキーのコードを Smalltalk の kmap を逆に引いて求める（kmap[k] = 文字 となる k）。
    #   kmap がまだ無いとき（junta 前）は文字のコードをそのまま使う。
    def paste_codes(text)
      bad = []
      bytes = AltoText.from_disp_file(text.to_s.dup.force_encoding("UTF-8").scrub("~"), bad).bytes
      warn "Paste: characters not in the Alto character set, typed as ~: #{bad.uniq.join(' ')}" unless bad.empty?
      ut = @USER || @top&.clas
      km = ut && class_var(ut, "kmap")
      inv = {}
      if km.is_a?(Str)
        km.b.each_with_index { |x, i| k = i + 1; inv[x] = k if !inv.key?(x) || k == x }
      end
      bytes.filter_map do |x|
        next nil if x.zero? || x == 0o24             # 024 は入力待ちの印（写し取った文に入る U+E014）。打たない
        inv.empty? ? x : inv[x]                     # どのキーでも出せない文字は落とす
      end
    end

    # ---------- 写し取り: dispframe へ出た文字をクリップボードへ（Alt+C で始め、Alt+X でやめる） ----------
    #   DODSP に渡った文字と文字列をそのまま溜める。BS は最後の 1 字を消す。
    #   クリップボードへは AltoText で読みやすい UTF-8（改行 LF）にして、refresh のたびに（間を置いて）書く。
    def capture_on?
      !@capture.nil?
    end
    def capture_start
      @capture = []; @capture_dirty = true
    end
    def capture_stop
      capture_flush(true)
      @capture = nil
    end
    def capture_output(v)
      return unless @capture
      if v.is_a?(Str) then @capture.concat(v.b)
      elsif v.is_a?(Integer)
        v == 0o10 ? @capture.pop : @capture << (v & 0xFF)
      end
      @capture_dirty = true
    end
    def capture_text = AltoText.to_disp_file(@capture.pack("C*"))
    def capture_flush(force = false)
      return unless @capture && @capture_dirty && @view
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      return if !force && @capture_t && now - @capture_t < 0.3
      @capture_t = now; @capture_dirty = false
      @view.set_clipboard(capture_text)
    end

    def expand_paste_marker
      return unless @script_keys && @script_keys.first == :paste
      @script_keys[0, 1] = paste_codes(File.read(ENV["PASTE"] || "paste.txt", mode: "rb"))
    end

    def code35
      x = ival(@SELF[ARG0])
      raise STError, "mouse: bad arg" if x < 0 || x > 9
      v = case x
          when 8 then @view ? @view.mouse_x : 0
          when 9 then @view ? @view.mouse_y : 0
          else (@view ? @view.buttons : 0) & x
          end
      sval(v); :EL1
    end

    alias code26_load code26
    def code26
      ok, = peek(q("_"))
      return code26_load if ok
      adr = ival(@SELF[ARG0]) & 0xFFFF
      v = case adr
          when 0o424 then @view ? @view.mouse_x : 0
          when 0o425 then @view ? @view.mouse_y : 0
          when 0o430 then (Process.clock_gettime(Process::CLOCK_MONOTONIC) / RTC_TICK).to_i & 0xFFFF   # 実機の RTC は 1024 × 38.08µs ごと
          when 0o177030                                   # マウスのボタン（下 3 ビット）とキーセット（0o370）。押すと 0
            0xFFFF & ~(@view ? (@view.buttons & 7) | (@view.keyset.to_i & 0o370) : 0)
          when 0o420 then @junta_done ? 0o72 : 0
          else core[adr]
          end
      sval(int16(v)); :ERET
    end



    # ---------- 仮の番地（leech 用） ----------
    #   leech は「オブジェクトの i 番目の語」を読み書きする。網のオブジェクトに仮の番地を振り、
    #   VMEM と同じ並びの語として見せる（vmem_write.rb の書き出しと同じ形）
    # 386 以上（と -129 以下）の整数は、本物では number の物（[NCLAS, 値] の 2 語）。leech で見るときだけ箱にする
    BigBox = Struct.new(:value)
    def bigbox(v) = ((@bigbox ||= {})[v] ||= BigBox.new(v))
    def small_int?(v) = v.is_a?(Integer) && (v + 0o200 + 0o4012).between?(0o4012, 0o5013)

    def vaddr(o)
      @vaddr ||= {}; @vobj ||= {}
      @vaddr[o.object_id] ||= begin
        fixed = { MASTER: 0o5210, NCLAS: 0o5260, LSCLA: 0o5350, ATCLS: 0o5430, SCLAS: 0o5470, ARCLS: 0o5540, FPCLAS: 0o5610 }
        a = if o.is_a?(Tbl) && o.role && fixed[o.role] then fixed[o.role]
            elsif o.equal?(@top&.clas) then 0o4010
            elsif o.equal?(@EMPTY) then 0o5126
            else
              @vnext ||= 0o40000
              n = (vsize(o) + 7) & ~7
              a = @vnext; @vnext += n
              raise STError, "leech: address space exhausted" if @vnext > 0o160000
              a
            end
        @vobj[a] = o
        a
      end
    end

    def vsize(o)
      case o
      when Tbl then 4 + 2 * (o.mask + 1)
      when Vec then 2 + o.len
      when Str then 2 + (o.len + 1) / 2
      when Inst then 1 + o.f.size
      when Flo then 4
      when Arec then 7 + o.loc.size
      when BigBox then 2
      else 2
      end
    end

    def vword(v)
      case v
      when nil then 0o177777
      when Atom then v.a
      when Integer
        small_int?(v) ? v + 0o200 + 0o4012 : vaddr(bigbox(v))
      else vaddr(v)
      end
    end

    def vvalue(w)
      w &= 0xFFFF
      return nil if w == 0o177777
      return atom(w) if w < 0o4000
      return w - 0o4012 + (-0o200) if w.between?(0o4012, 0o5013)
      o = @vobj && @vobj[w]
      return o.value if o.is_a?(BigBox)
      o || int16(w)
    end

    def vclassword(o)
      case o
      when Tbl then 0o5210
      when Vec then 0o5350
      when Str then 0o5470
      when Flo then 0o5610
      when Inst then o.klass ? vaddr(o.klass) : 0
      when Arec then vaddr(o.clas)
      when BigBox then 0o5260
      else 0
      end
    end

    # 参照数（本物の語 0 の下 3 ビット）: 数えるのは VMEM と同じ所（vmem_write.rb の規則）。
    #   表の値（記述子なし）・ベクタの要素・インスタンスの欄・活性化の MESS GLOB RETN INST と局所変数・
    #   アトムの枠（印字名）・SELF・VALUE。（参照の数 − 1）を 7 で頭打ち。
    #   大きな整数は Ruby では値でしかないので、同じ値の入った所をすべて数える（近似）。
    def live_refcount(o)
      hit = o.is_a?(BigBox) ? ->(v) { v.is_a?(Integer) && v == o.value } : ->(v) { v.equal?(o) }
      n = 0
      n += 1 if o.is_a?(Str) && @atoms.cells.each_key.any? { |a| @pnames&.[](a).equal?(o) }
      n += 1 if hit.(@SELF)
      n += 1 if hit.(@VALUE)
      seen = {}
      stack = [@USER || @top&.clas, @top, @SELF, @VALUE, *@fixed.values]
      until stack.empty?
        x = stack.pop
        next unless x.is_a?(Tbl) || x.is_a?(Vec) || x.is_a?(Inst) || x.is_a?(Arec)
        next if seen[x.object_id]
        seen[x.object_id] = true
        counted, others = case x
                          when Tbl then [(0..x.mask).filter_map { |i| x.vals[i] if x.names[i] && (x.names[i] & FMASK).zero? }, []]
                          when Vec then [x.e, []]
                          when Inst then [x.f, [x.klass]]
                          when Arec then [[x.mess, x.glob, x.retn, x.inst].reject { |v| v.equal?(x) } + x.loc, [x.clas, x.code]]
                          end
        counted.each { |v| n += 1 if hit.(v) }
        stack.concat(counted).concat(others)
      end
      [[n - 1, 0].max, 7].min
    end

    # オブジェクト o の i 番目の語（[値, 語]）
    def vread(o, i)
      return [nil, vclassword(o) | live_refcount(o)] if i.zero? && !o.is_a?(Arec)
      case o
      when Vec then i == 1 ? [o.len, o.len] : (v = o.e[i - 2]; [v, vword(v)])
      when Str
        return [o.len, o.len] if i == 1
        h = o.b[2 * (i - 2)] || 0o377; l = o.b[2 * (i - 2) + 1] || 0o377
        w = (h << 8) | l; [w, w]
      when Inst then (v = o.f[i - 1]; [v, vword(v)])
      when Tbl
        case i
        when 1 then [o.mask, o.mask]
        when 2 then [o.nvars, o.nvars]
        when 3 then w = vaddr(o) + 5 + 2 * (o.do_idx || 0); [w, w]
        else
          k = (i - 4) / 2
          if (i - 4).even? then w = o.names[k] || 0o177777; [vvalue(w), w]   # 名前の語（記述子なしならアトム）
          else
            n = o.names[k]
            v = o.vals[k]
            n && (n & FMASK) != 0 ? [v, v || 0o177777] : [v, vword(v)]
          end
        end
      when Arec
        case i
        when 0 then [o.clas, vaddr(o.clas)]
        when 1 then w = vaddr(o.code) + 1 + o.pc; [w, w]
        when 2 then m = o.mode.is_a?(Integer) ? o.mode : 0o177000; [m, m]
        else v = o[i]; [v, vword(v)]
        end
      when Flo then w = o.words[i - 1]; [w, w]
      when BigBox then i == 1 ? [o.value, o.value & 0xFFFF] : [nil, 0]
      else [nil, 0]
      end
    end

    def vwrite(o, i, v)
      case o
      when Vec then o.e[i - 2] = v if i >= 2
      when Inst then o.f[i - 1] = v if i >= 1
      when Arec then o[i] = v if i >= 3
      when Str
        w = ival(v) & 0xFFFF
        o.b[2 * (i - 2)] = w >> 8; o.b[2 * (i - 2) + 1] = w & 0xFF
      when Tbl
        k = (i - 4) / 2
        o.vals[k] = v if i >= 4 && (i - 4).odd?
      end
    end

    # ---------- CODE 27 LEECH（CODE2.SR LEECHC） ----------
    def code27
      ok, = peek(q("["))
      return :EL1 unless ok
      @SELF.mode = :LEECH2
      :FETCH
    end
    def LEECH2
      @SELF[ARG0] = @VALUE
      ok, = peek(q("]"))
      raise STError, "Missing right bracket." unless ok
      bits = peek_amp
      @SELF[ARG0 + 1] = bits ? 1 : 0
      ok, = peek(q("_"))
      if ok
        @SELF.mode = :LEECH_ST
        return :FETCH
      end
      ptr = @SELF.inst.f[0]
      field = ival(@SELF[ARG0])
      val, word = leech_target(ptr, field)
      sval(bits ? int16(word) : val)
      :ARET
    end
    def peek_amp
      m = @SELF.mess; t = m.code.e[m.pc]
      if t.is_a?(Atom) && @atoms.name(t.a) == "&"
        m.pc += 1; true
      else false
      end
    end
    # LCHIN: 番地 = ptr の語 + field。ptr の語は本物どおり（小整数は 4212+v、大きな整数は number の物）。
    #   その番地を含む物があればその語を、なければ core を読む。戻り値 [物, 添字] か [nil, 番地]
    def leech_locate(ptr, field)
      if ptr.is_a?(Tbl) || ptr.is_a?(Vec) || ptr.is_a?(Str) || ptr.is_a?(Inst) || ptr.is_a?(Flo) || ptr.is_a?(Arec)
        return [ptr, field] if field >= 0 && field < vsize(ptr)
      end
      ptr = bigbox(ptr) if ptr.is_a?(Integer) && !small_int?(ptr)
      return [ptr, field] if ptr.is_a?(BigBox) && field >= 0 && field < 2
      a = (vword(ptr) + field) & 0xFFFF
      @vobj&.each { |va, o| return [o, a - va] if a >= va && a < va + vsize(o) }
      [nil, a]
    end
    def leech_target(ptr, field)
      o, i = leech_locate(ptr, field)
      return vread(o, i) if o
      w = core[i]; [vvalue(w), w]
    end
    def LEECH_ST
      ptr = @SELF.inst.f[0]; field = ival(@SELF[ARG0])
      bits = @SELF[ARG0 + 1] == 1
      o, i = leech_locate(ptr, field)
      if o.nil? then core[i] = bits ? ival(@VALUE) & 0xFFFF : vword(@VALUE)
      elsif !o.is_a?(BigBox) then vwrite(o, i, bits ? vvalue(ival(@VALUE)) : @VALUE)
      end
      :ARET
    end

    # ---------- CODE 14 RDSCAN（READ.SR RDSCC。tablscan の next） ----------
    # インスタンスの欄: f[0]=source f[1]=type f[2]=seq f[3]=isfil f[4]=nxtchr
    def code14
      @SELF.mode = :RDS2
      :FETCH
    end
    def RDS2
      ins = @SELF.inst
      @rds = { mask: ival(@VALUE), tpc: @SELF.pc, ins: ins }
      seq = ins.f[2]; seq.f[0] = 0                      # seq reset
      c = ival(ins.f[4] || 0)
      return rds_put(c) if @rds[:mask].zero?
      rds_loop(c)
    end
    def rds_loop(c)
      ins = @rds[:ins]
      type = ins.f[1]
      t = (type.b[c] || 0)
      return rds_done(c) if (@rds[:mask] & t).zero?
      rds_put(c)
    end
    def rds_put(c)
      ins = @rds[:ins]
      seq_put(ins.f[2], c & 0xFF)
      src = ins.f[0]
      if !ins.f[3].nil? && fdata[src.object_id]            # isfil: ファイルから直接
        nc = file_getc(src)
        return @rds[:mask].zero? ? rds_done(nc) : rds_loop(nc)
      end
      @SELF.pc = @rds[:tpc]                                 # source next（own code の next を読ませる）
      @TOKEN = src; @MESSX = @GLOBX = @SELF
      @rds_stack = (@rds_stack || []) << @rds
      @SELF.mode = :RDS_SRCN1
      :EFIND
    end
    def RDS_SRCN1
      @rds = @rds_stack.pop
      c = ival(@VALUE)
      return rds_done(c) if @rds[:mask].zero?
      rds_loop(c)
    end
    def rds_done(c)
      ins = @rds[:ins]
      ins.f[4] = c
      seq = ins.f[2]; n = ival(seq.f[0]); buf = seq.f[1]
      str = Str.new(buf.b[0, n])
      if @rds[:mask].zero?
        sval(atom(@atoms.intern(str.b.pack("C*"))))
      else
        sval(str)
      end
      :ERET
    end

    # ---------- CODE 50 ファイル（手元のフォルダで置き換える） ----------
    # インスタンスの欄: dirinst fname sadr rvec leader curadr bytec dirty status nextp backp lnused numch pagen version sn1 sn2
    FI = { dirinst: 0, fname: 1, sadr: 2, rvec: 3, leader: 4, curadr: 5, bytec: 6, dirty: 7, status: 8, nextp: 9,
           backp: 10, lnused: 11, numch: 12, pagen: 13, version: 14, sn1: 15, sn2: 16 }
    VIRTUAL_FILES = %w[SYSDIR SYS.STAT]

    def fdata = (@fdata ||= {})

    def host_path(name)
      n = name.sub(/\.\z/, "")
      dir = @hostdir || "."
      hit = Dir.children(dir).find { |c| c.casecmp?(n) || c.casecmp?(n + ".") }
      hit && File.join(dir, hit)
    end

    # ---- 読みやすい UTF-8 との変換 ----
    #   utf8_mode（環境変数 ST72_UTF8 でも指定できる）
    #     :mirror  （既定）Smalltalk のテキストを書き出したら、同じ名前の読みやすい版を utf8/ フォルダにも書く
    #     :replace  テキストはホストのファイル自体を読みやすい版（UTF-8・LF）で書く
    #     :off      変換しない
    #   読むときは、どのモードでも、UTF-8 で書かれたテキストなら Alto の文字に直して渡す（:off を除く）
    MIRROR_DIR = "utf8"
    attr_writer :utf8_mode
    def utf8_mode = (@utf8_mode ||= (ENV["ST72_UTF8"] || "mirror").to_sym)

    def host_read(path)
      raw = File.binread(path)
      return raw.bytes if utf8_mode == :off || !AltoText.disp_text?(raw)
      bad = []
      out = AltoText.from_disp_file(raw, bad)
      warn "#{File.basename(path)}: characters not in the Alto character set, read as ~: #{bad.uniq.join(' ')}" unless bad.empty?
      out.bytes
    end

    def smalltalk_text?(d, raw)
      File.extname(d[:path]).casecmp?(".sm") ? !raw.include?("\x00") : AltoText.alto_text?(raw)
    end

    def host_write(d)
      raw = d[:bytes].pack("C*")
      text = utf8_mode != :off && smalltalk_text?(d, raw)
      if text && utf8_mode == :replace
        File.binwrite(d[:path], AltoText.to_disp_file(raw))
      else
        File.binwrite(d[:path], raw)
      end
      return unless text && utf8_mode == :mirror
      dir = File.join(File.dirname(d[:path]), MIRROR_DIR)
      Dir.mkdir(dir) unless Dir.exist?(dir)
      File.binwrite(File.join(dir, File.basename(d[:path])), AltoText.to_disp_file(raw))
    end

    def file_name(fi) = (s = fi.f[FI[:fname]]).is_a?(Str) ? s.b.pack("C*") : name_of(s).to_s

    # ページ（512 バイト）を sadr に読み、pagen・numch・nextp をそろえる
    def file_set(fi, page, byte, write: false)
      d = fdata[fi.object_id]
      size = d[:bytes].size
      lastpage = [(size + 511) / 512, 1].max
      if byte >= 512
        page += byte / 512; byte %= 512
      end
      page = 1 if page < 1
      if !write && (page > lastpage || (page == lastpage && byte > size - 512 * (lastpage - 1)))
        page = lastpage; byte = size - 512 * (lastpage - 1)
      end
      chunk = d[:bytes][(page - 1) * 512, 512] || []
      sadr = fi.f[FI[:sadr]]
      sadr = fi.f[FI[:sadr]] = Str.new(Array.new(512, 0)) unless sadr.is_a?(Str) && sadr.len >= 512
      sadr.b[0, chunk.size] = chunk
      fi.f[FI[:pagen]] = page
      fi.f[FI[:bytec]] = byte
      fi.f[FI[:numch]] = [chunk.size, 0].max
      fi.f[FI[:nextp]] = page < lastpage ? 1 : 0
      fi.f[FI[:status]] = 0
    end

    def file_pos(fi) = (ival(fi.f[FI[:pagen]]) - 1) * 512 + ival(fi.f[FI[:bytec]])

    def file_getc(fi)
      d = fdata[fi.object_id]; p = file_pos(fi)
      return 0 if p >= d[:bytes].size
      file_set(fi, ival(fi.f[FI[:pagen]]), ival(fi.f[FI[:bytec]]) + 1)
      d[:bytes][p]
    end

    # SYSDIR. を、手元のフォルダの一覧から Alto のディレクトリの形で作る（altofs.py の entries と同じ形）
    #   項目 = [(1<<10)|語数, sn1, sn2, 版, 0, リーダーの番地] + BCPL 文字列の名前（末尾に「.」、語境界まで詰める）
    def synth_sysdir
      names = %w[SYSDIR. SYS.STAT.]
      Dir.children(@hostdir || ".").sort.each do |c|
        next unless File.file?(File.join(@hostdir || ".", c))
        n = c.end_with?(".") ? c : c + "."
        next if n.bytesize > 39 || names.any? { |x| x.casecmp?(n) }
        names << n
      end
      words = []
      names.each_with_index do |n, k|
        nb = [n.bytesize] + n.b.bytes
        nb << 0 if nb.size.odd?
        ent = [0, 0, k + 1, 1, 0, k + 1] + nb.each_slice(2).map { |h, l| (h << 8) | l }
        ent[0] = (1 << 10) | ent.size
        words.concat(ent)
      end
      words.flat_map { |w| [w >> 8, w & 0xFF] }
    end

    # SYS.STAT.: ビット表（Alto の 1 台分 = 609 語）。すべて空き（0）とし、最後に通し番号の 2 語
    def synth_sysstat = Array.new(609 * 2 + 4, 0)

    def file_open(fi, create:)
      name = file_name(fi)
      base = name.sub(/\.\z/, "").upcase
      bytes = if base == "SYSDIR" then synth_sysdir
              elsif base == "SYS.STAT" then synth_sysstat
              elsif (p = host_path(name)) then host_read(p)
              elsif create then []
              end
      return false if bytes.nil?
      fdata[fi.object_id] = { inst: fi, bytes: bytes, path: host_path(name) || File.join(@hostdir || ".", name.sub(/\.\z/, "")), name: name }
      file_set(fi, 1, 0)
      true
    end

    def code50
      fi = @SELF.inst
      raise STError, "Smalltalk is confused. (file nil)" if fi.nil?
      n = ival(@VALUE)
      case n
      when 1 then file_open(fi, create: true) ? :EL1 : rfalse
      when 2 then file_open(fi, create: false) ? :EL1 : rfalse
      when 3, 19 then file_open(fi, create: true) ? :EL1 : rfalse
      when 24 then (host_path(file_name(fi)) || VIRTUAL_FILES.include?(file_name(fi).sub(/\.\z/, "").upcase)) ? :EL1 : rfalse
      when 4, 5 then @file_write = n == 5; fetch_ints(2, :file_setpos)
      when 13 then file_set(fi, 0o37777, 0); sval(fi); :ERET
      when 11                                             # reset。SYSDIR. はフォルダの今の中身で作り直す
        d = fdata[fi.object_id]
        d[:bytes] = synth_sysdir if d && d[:name].sub(/\.\z/, "").casecmp?("SYSDIR")
        file_set(fi, 1, 0); sval(fi); :ERET
      when 10
        d = fdata[fi.object_id]
        file_pos(fi) >= d[:bytes].size ? (sval(fi); :ERET) : rfalse
      when 25 then sval(file_getc(fi)); :ARET
      when 6                                              # GFWD: 語境界にそろえてから 2 バイト
        file_getc(fi) if file_pos(fi).odd?
        a = file_getc(fi); b = file_getc(fi)
        sval(int16((a << 8) | b)); :ARET
      when 16 then @SELF.mode = :FILE_GETS2; :FETCH
      when 17 then @SELF.mode = :FILE_PUTS2; :FETCH
      when 7 then fetch_ints(1, :file_putw)
      when 18 then fetch_ints(1, :file_rel)
      when 12
        d = fdata[fi.object_id]
        host_write(d) if d && d[:dirty]
        d[:dirty] = false if d
        sval(fi); :ERET
      when 9 then file_savem(fi)
      when 8 then file_loadm(fi)
      when 14 then fetch_ints(2, :file_shorten)
      when 15
        p = host_path(file_name(fi)); File.delete(p) if p
        :EL1
      else raise NotImplementedError, "CODE 50 function #{n}"
      end
    end
    # ---------- save / load（CODE 50 の 9・8）: Smalltalk の世界まるごとを書き出し、読み戻す ----------
    #   本物は Alto のメモリ全体を Swat 形式で書くが、Ruby 版は評価器の状態を Marshal で書く（本物とは互換でない）。
    #   save はファイルの instance を返す。load すると save した瞬間に戻り、その save が false を返す。
    SAVE_MAGIC = "ST72RB-SAVE 1\n".b
    SAVE_SKIP = %i[@reader @src @keyboard @log @script_keys @steps @trace @files @default_font_bytes @hostdir
                   @utf8_mode @screen @fonts @view @capture @capture_dirty @capture_t @last_refresh @vaddr
                   @dsp_t @fdata @esc_at @esc_pending].freeze

    def file_savem(fi)
      d = fdata[fi.object_id] or raise STError, "Smalltalk is confused. (save: file not open)"
      h = {}
      instance_variables.each { |iv| h[iv] = instance_variable_get(iv) unless SAVE_SKIP.include?(iv) }
      h[:dsp_t] = dsp_t.to_a
      h[:fdata] = fdata.values.map { |x| x.equal?(d) ? x.merge(bytes: [], dirty: false) : x }
      h[:screen] = setup_screen.words
      raw = SAVE_MAGIC + Marshal.dump(h)
      File.binwrite(d[:path], raw)
      d[:bytes] = raw.bytes; d[:dirty] = false
      sval(fi); :ERET
    end

    def file_loadm(fi)
      d = fdata[fi.object_id] or raise STError, "Smalltalk is confused. (load: file not open)"
      raw = File.binread(d[:path]).b
      raise STError, "Not a Ruby Smalltalk-72 image." unless raw.start_with?(SAVE_MAGIC)
      h = Marshal.load(raw[SAVE_MAGIC.size..])
      h.each { |k, v| instance_variable_set(k, v) if k.to_s.start_with?("@") }
      @dsp_t = nil
      h[:dsp_t].each { |k, v| dsp_t[k] = v }
      @fdata = {}
      h[:fdata].each { |x| @fdata[x[:inst].object_id] = x }
      @vaddr = {}
      (@vobj || {}).each { |a, o| @vaddr[o.object_id] = a }
      @fonts = {}
      setup_screen.words.replace(h[:screen])
      refresh(true)
      rfalse                                              # 戻った先の save は false を返す
    end

    def file_setpos(page, byte)
      file_set(@SELF.inst, page, byte, write: @file_write); sval(@SELF.inst); :ERET
    end
    def FILE_GETS2
      s = @VALUE; fi = @SELF.inst
      (0...s.len).each { |i| s.b[i] = file_getc(fi) } if s.is_a?(Str)
      sval(s); :ARET
    end
    def file_putc(fi, c)
      d = fdata[fi.object_id]; p = file_pos(fi)
      d[:bytes][p] = c & 0xFF
      d[:dirty] = true
      file_set(fi, ival(fi.f[FI[:pagen]]), ival(fi.f[FI[:bytec]]) + 1, write: true)
    end
    def FILE_PUTS2
      v = @VALUE; fi = @SELF.inst
      if v.is_a?(Str) then v.b.each { |c| file_putc(fi, c) }
      elsif v.is_a?(Inst) && fdata[v.object_id]
        loop { break if file_pos(v) >= fdata[v.object_id][:bytes].size; file_putc(fi, file_getc(v)) }
      else file_putc(fi, ival(v))
      end
      :ERET
    end
    def file_putw(w)
      fi = @SELF.inst
      file_putc(fi, 0) if file_pos(fi).odd?
      file_putc(fi, (w >> 8) & 0xFF); file_putc(fi, w & 0xFF); :ERET
    end
    def file_rel(n)
      fi = @SELF.inst; p = file_pos(fi) + n
      file_set(fi, p / 512 + 1, p % 512); sval(fi); :ERET
    end
    def file_shorten(page, byte)
      fi = @SELF.inst; d = fdata[fi.object_id]
      d[:bytes] = d[:bytes][0, (page - 1) * 512 + byte]; d[:dirty] = true
      file_set(fi, page, byte); sval(fi); :ERET
    end
  end
end
