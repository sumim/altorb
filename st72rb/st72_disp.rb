# st72_disp.rb — CODE 51（dispframe）を Nova のソースから書き写したもの
#   元: DSPCH.SR GTINS.SR CKPAR.SR SETUP.SR OPEN.SR PSTRG.SR MAZUR.SR CKSTF.SR LNOUT.SR SCAN.SR SETXY.SR
#       NEWLN.SR SCROL.SR BKSPC.SR UPDAT.SR CLRWF.SR CLREM.SR INSEC.SR FNDMS.SR、SSCAN.SR の SMF と複写
#   ・静的変数（GTINS の「コア常駐の表」など）は原典どおり呼び出しをまたいで残す。
#     前の呼び出しの値がそのまま使われる箇所（PSTRG が何も描かずに戻ったあとの UPDAT など）も原典に合わせる。
#   ・JMP @.EVAL / @.ERET / @.ARET と、深い所からの GOTMS・CHKMS への飛び越しは throw で表す。
#   ・SCAN（マイクロコードの CONVERT）は、DWA/DBA の代わりに画素の位置 @d[:scanx]・@d[:scany] で表す。
#   ・表は [x, 幅, y, 高さ, 5 語目] の配列。5 語目は CLEAR の clearvalue などで、ここではいつも 0。
module ST72
  class VM
    CR = 0o15; BS = 0o10; SPC = 0o40; QUOTE = 0o47
    STRMD = 0o400; CHRMD = 0o377; BFCON = 0o10
    X = 0; W = 1; Y = 2; H = 3

    def dsp_d = (@dsp_d ||= Hash.new(0))
    def dsp_t
      @dsp_t ||= Hash.new { |h, k| h[k] = [0, 0, 0, 0, 0] }.tap { |t| t[:dsp] = [0, SCREEN_W, 0, SCREEN_H, 0] }
    end

    # ---------- 入口（DSPCH） ----------
    def code51
      n = ival(@VALUE)
      dsp_exit do
        case n
        when 0 then dodsp1
        when 1 then dsp_clear
        when 2 then stscl
        when 3 then showc
        when 4 then fcler
        when 5 then wcler
        when 6 then dsp_d[:mtoks] += 1; dsp_find_all          # FDTOK
        when 7 then dsp_d[:mchrs] += 1; dsp_find_all          # FDCHR
        when 8 then dsp_d[:mwrds] += 1; dsp_d[:mtoks] += 1; dsp_find_all   # FDWRD は FDTOK へ落ちる
        else unimp
        end
      end
    end

    # 出口: :EL1（EVAL）・:ERET・:ARET・[:FETCH] などの印を受け取る
    def dsp_exit
      r = catch(:dsp) { yield }
      r
    end
    def dsp_eval = throw(:dsp, :EL1)
    def dsp_reply(n) = (sins(:reply, n); dsp_eval)
    def unimp = dsp_reply(-1)

    def dfget(df, k) = ival(df.f[DF[k]] || 0)
    def sins(k, v) = @SELF.inst.f[DF[k]] = int16(v)
    def lins(k) = ival(@SELF.inst.f[DF[k]])

    # ---------- GTINS: インスタンスをコア常駐の表へ ----------
    def gtins
      d = dsp_d; t = dsp_t; df = @SELF.inst
      d[:instc] = df
      v = (0..14).map { |i| ival(df.f[i]) }          # SRLSI 1..17（LNST が IVAL する）
      t[:win][0, 4] = v[0, 4]; t[:frm][0, 4] = v[4, 4]
      d[:last], d[:mark], d[:lsln], d[:chrx], d[:chry], d[:rply], d[:just] = v[8, 7]
      buf = df.f[DF[:buf]]
      raise STError, "Smalltalk is confused. (dispframe buf)" unless buf.is_a?(Str)
      d[:buf] = buf; d[:bfln] = buf.len
      f = df.f[DF[:font]]
      if f.is_a?(Str) && f.len > 100
        d[:ffont] = f
        @dsp_font = (@fonts ||= {})[f.object_id] ||= AlFont.new(f.b.pack("C*"))
      elsif d[:opnsw] <= 0
        @dsp_font = dsp_svfnt
      end
    end

    def dsp_svfnt = (@dsp_svfnt ||= AlFont.new(@default_font_bytes))
    def dsp_font = (@dsp_font ||= dsp_svfnt)
    def getwd(c) = dsp_font.advance(c & 0xFF)
    def getht = dsp_font.height

    # ---------- INSEC / COPY ----------
    def insec(a, b, c, copy: false)
      ta = dsp_t[a]; tb = dsp_t[b]; tc = dsp_t[c]
      [X, Y].each do |o|
        mx = ta[o]; mr = mx + ta[o + 1]
        nx = tb[o]; nr = nx + tb[o + 1]
        ix = nx >= mx ? nx : mx
        tc[o] = ix
        r = nr <= mr ? nr : mr
        w = r - ix
        return false unless copy ? w >= 0 : w > 0
        tc[o + 1] = w
      end
      true
    end

    # ---------- CKPAR ----------
    def ckpar
      t = dsp_t; d = dsp_d
      dsp_reply(1) unless insec(:dsp, :win, :real)
      t[:win][0, 4] = t[:real][0, 4]
      fh = getht
      dsp_reply(3) unless t[:real][H] >= fh
      t[:frm][H] = fh unless t[:frm][H] >= fh
      dsp_reply(2) unless insec(:win, :frm, :real)
      t[:real][H] = t[:win][H]
    end

    # ---------- OPEN / SETUP ----------
    def dsp_open
      dsp_d[:opnsw] += 1
      @dsp_svfnt = dsp_font
    end

    def setup
      d = dsp_d; t = dsp_t
      dsp_open unless d[:opnsw] > 0
      d[:mstrg] = d[:lstrg] = d[:buf]
      d[:mrbd] = d[:last]
      t[:in][Y] = t[:frm][Y]
      d[:frbt] = t[:frm][Y] + t[:frm][H]
      t[:in][X] = t[:frm][X]; t[:in][W] = t[:frm][W]
      d[:frrt] = t[:frm][X] + t[:frm][W]
      d[:wnbt] = t[:win][Y] + t[:win][H]
      d[:frbt] = d[:wnbt] unless d[:frbt] <= d[:wnbt]
      d[:hitsw] = d[:rply] = d[:lstc] = d[:thisline] = d[:dumsw] = d[:initsw] = 0
      if d[:mood] > CHRMD
        setup_bsrtn
      else
        if d[:mood] == BS && d[:last] < d[:lsln]      # CKCNT: 前の行へ戻ったら全体を描き直す
          return setup_bsrtn
        end
        d[:mlbd] = d[:llbd] = d[:lsln]
        t[:in][Y] = d[:chry]
      end
    end
    def setup_bsrtn
      d = dsp_d
      d[:mlbd] = d[:llbd] = 1
      d[:bsjst] = -1
    end

    # ---------- SMF（SSCAN.SR）: 部分文字列を前から 1 字ずつ ----------
    #   ブロックは [:cont, a2] か [:stop, a0, a1, a2] を返す。
    #   使い切ったら [:done, a1, a2]（a1 は最後に渡した添字。空なら lb で、a2 は ub に壊れる）
    def smf(str, lb, ub, a2)
      n = ub + 1 - lb
      return [:done, lb, ub] unless n > 0
      i = lb
      loop do
        c = str.b[i - 1] || 0
        r = yield(c, i, a2)
        return r if r[0] == :stop
        a2 = r[1]
        return [:done, i, a2] if (n -= 1).zero?
        i += 1
      end
    end

    # ---------- MAZUR: 1 行に入る字数を測る ----------
    #   戻り値 [a0（はみ出した字。使い切ったら -1）, a1（その添字）, a2（最後に入った字の右の x）]
    def mazur(lnrt, str, lb, ub, x)
      d = dsp_d
      d[:lstsp] = -1
      d[:nspc] = d[:tlchr] = d[:jstcr] = 0
      r = smf(str, lb, ub, x) do |c, i, a2|
        if c == CR                                     # CRCHK
          d[:jstcr] = c
          next [:stop, c, i, a2]
        end
        w = getwd(c)
        a2 += w
        if a2 > lnrt                                   # OVFLO
          a2 -= w
          a0, a1, a2 = ckspc(c, i, a2)
          next [:stop, a0, a1, a2]
        end
        a0, a2 = dospc(c, i, a2)
        [:cont, a2]
      end
      if r[0] == :stop
        r[1, 3]
      else
        d[:nspc] = -1
        [-1, r[1] + 1, r[2]]
      end
    end

    # CKSTF: DOSPC（空白なら位置を覚える）と CKSPC（行の中に空白があれば、そこで切る）
    def dospc(c, a1, a2)
      d = dsp_d
      unless c == SPC
        d[:tlchr] += 1
        return [c, a2]
      end
      if d[:tlchr] > 0
        d[:tlchr] = 0; d[:nspc2] = 0
      end
      d[:spcx] = a2
      d[:lstsp] = a1
      d[:nspc] += 1
      d[:nspc2] += 1
      return [c, a2] unless d[:lstc] > 0
      a2 += getwd(SPC)
      d[:spcx] = a2
      [SPC, a2]
    end

    def ckspc(a0, a1, a2)
      d = dsp_d
      d[:lstc] += 1
      a0, a2 = dospc(a0, a1, a2)
      d[:lstc] = 0
      if d[:lstsp] >= 0
        a2 = d[:spcx]
        a1 = d[:lstsp] + 1
      end
      [a0, a1, a2]
    end

    # ---------- PSTRG: 文字列を行ごとに窓へ ----------
    def pstrg
      d = dsp_d; t = dsp_t
      loop do                                          # BGLOP
        return unless d[:last] > 0
        setup
        loop do                                        # LOOP
          a0, a1, a2 = mazur(d[:frrt], d[:mstrg], d[:mlbd], d[:mrbd], t[:frm][X])
          endv = a0
          d[:mazx] = a2
          d[:llbd] = d[:lsln] = d[:mlbd]
          a1 += 1 if a0 == CR
          d[:mlbd] = a1
          a1 -= 1
          d[:lrbd] = a1
          if a1 >= d[:mrbd]
            endv = -1; a0 = -1
          end
          a2 = d[:mood]
          a2 = 0 if a2 != BS && a2 != -1 && a2 <= CHRMD && a0 == -1
          t[:in][H] = getht
          lnout(a2)
          return if endv == -1
          next if newln
          d[:wnovr] = 1                                # OFBOT
          scrol
          break
        end
      end
    end

    # ---------- NEWLN ----------
    def newln
      d = dsp_d; t = dsp_t
      fh = getht
      a1 = t[:in][Y] + fh
      return false unless a1 <= d[:wnbt] - fh
      t[:in][Y] = a1
      d[:chry] = a1
      a2 = d[:frbt] - fh
      unless a1 <= a2                                  # FXHIT
        a1 -= a2
        a1 += t[:frm][H]
        a2 = t[:frm][Y] + a1
        if a2 <= d[:wnbt]
          t[:frm][H] = a1; d[:frbt] = a2
        else                                           # FMOVR
          d[:frbt] = d[:wnbt]
          a2 -= d[:wnbt]
          t[:frm][H] = a1 - a2
        end
        d[:hitsw] = 1
      end
      true
    end

    # ---------- LNOUT: 1 行を描く ----------
    def lnout(clrcd)
      d = dsp_d; t = dsp_t
      return fndchr if d[:mchrs] > 0
      return fndtok if d[:mtoks] > 0
      return unless insec(:real, :in, :out)
      d[:outrt] = t[:out][X] + t[:out][W]
      if clrcd != 0
        stjst if d[:just] != 0
        dsp_clear_tbl(:out)
      end
      setxy(t[:out])
      d[:curx] = t[:in][X]
      d[:bmpsw] = t[:out][X] unless d[:curx] >= t[:out][X]
      smf(d[:lstrg], d[:llbd], d[:lrbd], 0) { |c, _i, a2| lnout_doit(c, a2) }
    end

    def lnout_doit(c, a2)
      d = dsp_d; t = dsp_t
      d[:chr] = c
      if d[:thisline] > 0 && c == SPC && (d[:cnt1] != 0 || d[:cnt2] > 0)
        a1 = d[:curx]; a3 = t[:out][X]; a0 = d[:nwid]   # CHKMOR
        a2 = a1; a1 += a0; d[:curx] = a1
        if a2 >= a3
          d[:bmpsw] = 0
          dojst
          return [:cont, a2]
        end
        return [:stop, 0, 0, a2] unless a1 <= d[:outrt]   # CHKSPN
        unless a1 > a3                                  # DUMJST
          d[:dumsw] += 1
          dojst
          d[:dumsw] = 0
          return [:cont, a2]
        end
        a1 -= a3
        svwid = a0; d[:nwid] = a1
        dojst
        d[:nwid] = svwid
        d[:bmpsw] = 0
        return [:cont, a2]
      end
      a0 = getwd(c)                                    # NORMAL
      a1 = d[:curx]; a3 = t[:out][X]
      a2 = a1; a1 += a0; d[:curx] = a1
      return [:cont, a2] unless a2 >= a3
      a1 = chkbmp(a2, a1) unless a2 == a3
      d[:bmpsw] = 0
      return [:stop, 0, 0, a2] unless a1 <= d[:outrt]
      scan(c)
      [:cont, a2]
    end

    def chkbmp(a2, a1)
      d = dsp_d
      return a1 unless d[:bmpsw] > 0
      a2 -= dsp_t[:out][X]
      svwid = d[:nwid]
      d[:nwid] = a2
      dojst
      d[:nwid] = svwid
      d[:cnt1] += 1
      d[:bmpsw] = 0
      d[:curx]
    end

    # DOJST: 空白 1 つ分（行揃えの幅）だけ書く位置を進める
    def dojst
      d = dsp_d
      unless d[:cnt1] > 0                              # TRY2
        a3 = d[:cnt2]
        unless a3 > 0                                  # DONEJST
          d[:thisline] = a3
          return
        end
        a0 = d[:cnt1]
        d[:cnt1] = a3
        d[:nwid] += 1
        d[:cnt2] = a0
      end
      justify(d[:nwid]) if d[:dumsw] == 0              # GOJUST
      d[:cnt1] -= 1                                    # OUTWIN
    end

    # STJST: 行揃えの準備（空白の幅 NWID と数 CNT1・CNT2）
    def stjst
      d = dsp_d
      return riton if d[:mood] == BS && d[:bsjst] != -1
      return riton if d[:jstcr] == CR                  # CARCHK
      return riton if d[:nspc] == -1
      return riton if d[:lstsp] == -1
      return riton if d[:nspc] == d[:nspc2]
      d[:nspc] -= d[:nspc2]
      d[:thisline] = d[:nspc]
      a0 = getwd(SPC)
      d[:spcwd] = a0
      a2 = d[:mazx]; a1 = d[:frrt]
      if a2 <= a1
        a1 -= a2
        loop do                                        # TRLON
          a1 += a0
          break if dsz(:nspc2)
        end
      else
        a2 -= a1                                       # CHKEQ
        if a2 < a0
          a1 = a0 - a2
          a0 = d[:spcwd]
        elsif a2 == a0                                 # CHKEQ2
          return riton if dsz(:nspc2)
          a1 = a0
        end
        loop do                                        # TRLON2
          break if dsz(:nspc2)
          a1 += a0
        end
      end
      d[:rbits] = a1                                   # SVBITS
      ns = d[:nspc]
      q, r = ns.zero? ? [0, 0] : [(a1 & 0xFFFF) / ns, (a1 & 0xFFFF) % ns]
      a3 = d[:spcwd] + q
      d[:nwid] = a3
      if q > 0
        d[:cnt2] = r
        d[:cnt1] = ns - r
      else                                             # REMONLY
        d[:cnt1] = r
        d[:cnt2] = q
        d[:nwid] = a3 + 1
      end
    end
    def riton = dsp_d[:thisline] = 0

    # DSZ: 1 減らし、0 になったら真（16 ビットで回る）
    def dsz(k)
      d = dsp_d
      d[k] = int16(d[k] - 1)
      d[k].zero?
    end

    # ---------- SETXY / SCAN / JUSTIFY ----------
    def setxy(tbl)
      dsp_d[:scanx] = tbl[X]; dsp_d[:scany] = tbl[Y]
    end
    def scan(c)
      d = dsp_d
      dsp_font.draw(setup_screen, c, d[:scanx], d[:scany], :or)
      d[:scanx] += getwd(c)
    end
    def justify(n) = dsp_d[:scanx] += n

    # ---------- CLEAR（表で）/ BMVCL + CLREM ----------
    def dsp_clear_tbl(k)
      tb = dsp_t[k]
      return unless insec(:dsp, k, :clr)
      c = dsp_t[:clr]
      rect_fill(c[X], c[W], c[Y], c[H], tb[4] || 0)
    end

    def bmvcl(src, dst)
      s = dsp_t[src]; dd = dsp_t[dst]
      dsp_t[:bsvs] = s.dup; dsp_t[:bsvd] = dd.dup
      return unless insec(:dsp, src, :blts) && insec(:dsp, dst, :bltd)
      rect_move(s[X], s[W], s[Y], [s[H], dsp_t[:bltd][H]].min, dd[X], dd[Y], dd[4] || 0)
      clrem(:bsvs, :bsvd)
    end

    def clrem(src, dst)
      s = dsp_t[src]; dd = dsp_t[dst]; g = dsp_t[:grbg]
      unless insec(src, dst, :grbg)                    # SONLY
        return unless insec(src, src, :grbg, copy: true)
        return dsp_clear_tbl(:grbg)
      end
      if s[Y] != dd[Y]
        g[X] = s[X]; g[W] = s[W]
        if s[Y] < dd[Y]
          g[Y] = s[Y]; g[H] = dd[Y] - s[Y]
        else                                           # CRSBT
          g[Y] = dd[Y] + dd[H]; g[H] = s[Y] + s[H] - g[Y]
        end
        dsp_clear_tbl(:grbg)
      end
      return if s[X] == dd[X]                          # DOSID
      g[Y] = s[Y]; g[H] = s[H]
      if s[X] < dd[X]
        g[X] = s[X]; g[W] = dd[X] - s[X]
      else                                             # DWNRT
        g[X] = dd[X] + dd[W]; g[W] = s[X] + s[W] - g[X]
      end
      dsp_clear_tbl(:grbg)
    end

    # SSCAN 5: s1[lb1..ub1] ← s2[lb2..ub2]（短いほうの長さだけ。重なりは方向で避ける）
    def sscan_copy(s1, lb1, ub1, s2, lb2, ub2)
      n = [ub1 - lb1 + 1, ub2 - lb2 + 1].min
      return unless n > 0
      src = (0...n).map { |k| s2.b[lb2 - 1 + k] || 0 }
      src.each_with_index { |c, k| s1.b[lb1 - 1 + k] = c if lb1 - 1 + k < s1.len }
    end

    # ---------- SCROL: 先頭の 1 行を捨てて 1 行分上へ ----------
    def scrol
      d = dsp_d; t = dsp_t
      buf = d[:buf]
      a0, a1, = mazur(t[:frm][X] + t[:frm][W], buf, 1, d[:bfln], t[:frm][X])
      a1 += 1 if a0 == CR
      tplen = a1
      n = a1 - 1
      crlst = d[:last]
      a0 = d[:last] - n; a0 = 0 unless a0 >= 0
      dclst = d[:last] = a0
      a0 = d[:mark] - n; a0 = 0 unless a0 >= 0
      d[:mark] = a0
      a0 = d[:lsln] - n; a0 = 1 unless a0 > 0
      d[:lsln] = a0
      fh = getht
      a1 = d[:chry] - fh
      a1 = t[:real][Y] unless a1 > t[:real][Y]
      d[:chry] = a1
      sscan_copy(buf, 1, dclst, buf, tplen, crlst)
      r = t[:real]
      h = r[H] - fh; h = 0 unless h >= 0
      t[:smv] = [r[X], r[W], r[Y] + fh, h, 0]
      t[:dmv] = [r[X], r[W], r[Y], h, 0]
      bmvcl(:smv, :dmv)
      d[:mood] = -1
    end

    def stscl
      gtins; ckpar
      scrol
      pstrg
      updat
    end

    # ---------- BKSPC / UPDAT ----------
    def bkspc
      d = dsp_d; t = dsp_t
      if d[:last] > 0
        return unless lins(:lstln) > d[:llbd]
      end
      t[:in][H] = getht                                # CLRIT
      t[:in][Y] = lins(:chary)
      dsp_clear_tbl(:bs) if insec(:real, :in, :bs)
    end

    def updat
      d = dsp_d; t = dsp_t
      bkspc if d[:mood] == BS
      s = d[:hitsw] + d[:wnovr]
      d[:rply] = if s.zero? then d[:hitsw]
                 elsif s.even? then 6
                 elsif d[:hitsw] > 0 then 4
                 else 5
                 end
      sins(:frmht, t[:frm][H])
      sins(:lstln, d[:llbd])
      sins(:reply, d[:rply])
      sins(:chary, t[:out][Y])
      sins(:charx, d[:mazx])
      sins(:mark, d[:mark])
      sins(:last, d[:last])
      @dsp_font = dsp_svfnt
      throw :dsp, :ERET
    end

    # ---------- CLEAR / FCLER / WCLER ----------
    def dsp_clear
      sins(:last, 0)
      sins(:lstln, 1)
      sins(:chary, lins(:frmy))
      fcler
    end
    def wcler
      gtins
      dsp_reply(1) unless insec(:dsp, :win, :real)
      dsp_clear_tbl(:real)
      dsp_reply(0)
    end
    def fcler
      gtins; ckpar
      dsp_t[:real][H] = dsp_t[:frm][H]
      dsp_clear_tbl(:real)
      dsp_reply(0)
    end

    # ---------- DODSP: 文字か文字列を足す ----------
    def dodsp1
      gtins; ckpar
      @SELF.mode = :DSP_DODSP2
      throw :dsp, :FETCH
    end
    def DSP_DODSP2
      dsp_exit do
        d = dsp_d
        d[:inpt] = inp = @VALUE
        capture_output(inp)
        inp.is_a?(Str) ? dodsp_str(inp) : dodsp_chr(ival(inp))
      end
    end

    def dodsp_chr(c)
      d = dsp_d
      d[:mood] = c
      a1 = d[:last]
      if c == BS                                       # BCKSP
        d[:last] -= 1 unless a1.zero?
      else
        a1 += 1
        unless a1 <= d[:bfln]                          # DOSCL
          scrol
          a1 = d[:last] + 1
        end
        d[:last] = a1
        d[:buf].b[a1 - 1] = c & 0xFF if a1 >= 1 && a1 <= d[:buf].len   # PTB
      end
      pstrg                                            # CHROU
      updat
    end

    def dodsp_str(inp)
      d = dsp_d
      slen = inp.len
      ends = 0
      d[:inrb] = 0
      d[:wnovr] = 0
      d[:dbuf] = d[:buf]
      a0 = d[:bfln] - d[:last]; a1 = d[:last]
      decvl = 0
      if slen <= a0                                    # 一度で入る
        d[:dslb] = a1 + 1
        d[:dsrb] = d[:last] = a1 + slen
        d[:inlb] = 1
        d[:inrb] = slen
        ends += 1
        d[:mood] = 1
      else                                             # NOFIT
        d[:inlb] = 1
        d[:mood] = 1
        ends = nil
      end
      loop do
        if ends.nil?                                   # STRLP
          a0 = d[:bfln] - d[:last]
          d[:dslb] = d[:last] + 1
          a0 = litbf if a0 < BFCON || !(d[:bfln] > slen)
          decvl = a0
          a2 = d[:inrb] + decvl
          if slen > a2
            d[:inrb] = a2
            d[:dsrb] = d[:last] = d[:bfln]
          else                                         # LSTIM
            d[:inrb] = slen
            a0 = slen - d[:inlb]
            a2 = d[:last] + 1 + a0
            d[:dsrb] = d[:last] = a2
            d[:dslb] = a2 - a0
            ends = 1
          end
        end
        sscan_copy(d[:dbuf], d[:dslb], d[:dsrb], inp, d[:inlb], d[:inrb])   # STRFX
        pstrg
        updat if ends && ends != 0
        ends = nil
        d[:inlb] += decvl
      end
    end

    def litbf
      d = dsp_d
      scrol
      if d[:last] > 0
        a0 = d[:bfln] - d[:last]
        d[:dslb] = d[:last] + 1
        a0
      else                                             # TINY
        d[:dslb] = 1
        d[:bfln]
      end
    end

    # ---------- SHOW と、マウスで探す（FDTOK・FDCHR・FDWRD） ----------
    def dsp_find_all
      dsp_d[:msesw] += 1
      fetch_ints(2, :dsp_gotmes)
      throw :dsp, :FETCH
    end
    def dsp_gotmes(x, y)
      dsp_d[:msex] = x; dsp_d[:msey] = y
      dsp_exit { showc }
    end

    def showc
      d = dsp_d
      d[:mood] = STRMD
      gtins; ckpar
      return nomse unless d[:msesw] > 0
      chkmsc
    end

    def chkmsc
      loop do
        r = catch(:dsp_chkms) do
          d = dsp_d; t = dsp_t
          sw = getwd(SPC)
          rx = t[:real][X]; rr = rx + t[:real][W] + sw
          unless d[:msex] >= rx && d[:msex] <= rr && d[:msey] >= t[:real][Y] && d[:msey] <= t[:real][Y] + t[:real][H]
            d[:rtnc] = -2                              # NTIN
            gotms
          end
          nomse
        end
        break r unless r == :again
      end
    end

    def nomse
      d = dsp_d
      pstrg
      updat unless d[:msesw] > 0
      d[:rtnc] = -1
      gotms
    end

    def gotms
      d = dsp_d
      d[:mtoks] = d[:mchrs] = d[:mwrds] = d[:msesw] = 0
      sval(Vec.new([d[:rtnc], d[:rtnx], d[:rtnw], d[:rtny]].map { |v| int16(v) }))
      throw :dsp, :ARET
    end

    # ---------- FNDMS ----------
    def fndchr
      d = dsp_d; t = dsp_t
      return unless d[:msey] <= t[:in][Y] + t[:in][H]
      litinit(t[:in][Y])
      r = smf(d[:lstrg], d[:llbd], d[:lrbd], 0) do |c, i, _a2|
        a2 = d[:mcurx]                                 # MSPCK
        d[:rtnx] = a2
        w = mwidth(c)
        d[:rtnw] = w
        a0 = a2 + w
        d[:mcurx] = a0
        next [:stop, c, i, a2] if d[:msex] <= a0
        [:cont, a2]
      end
      a1, a2 = r[0] == :stop ? r[2, 2] : r[1, 2]
      d[:rtnc] = a1                                    # FINISH
      d[:rtnx] = a2
      gotms
    end

    def mwidth(c)
      d = dsp_d
      return getwd(c) unless c == SPC && d[:thisline] != 0
      svwd = d[:nwid]                                  # JSTSPC
      d[:dumsw] = 1
      dojst
      d[:thisline] != 0 ? svwd : getwd(SPC)
    end

    def litinit(a2)
      d = dsp_d
      d[:rtny] = a2
      stjst if d[:just] != 0
      d[:mcurx] = dsp_t[:in][X]
    end

    def delim(c)
      d = dsp_d
      if c == QUOTE
        d[:qflg] = d[:qflg].zero? ? 1 : 0
        return false
      end
      c == SPC || c == CR
    end

    def fndtok
      d = dsp_d; t = dsp_t
      if d[:initsw].zero?
        d[:qflg] = 0; d[:rtnc] = 0; d[:initsw] = 1
      end
      a2 = t[:in][Y]; a3 = t[:in][H]
      d[:cntflg] = a3 if d[:qflg].zero?
      a3 += a2
      return picktok(a2) unless d[:msey] > a3
      smf(d[:lstrg], d[:llbd], d[:lrbd], -1) do |c, i, a2|   # LNPCK
        d[:chr] = c
        beforex(i, a2)
      end
    end

    # BEFOREX / NOTDELIM / CHKWRD（LNPCK と TKPCK が共に使う）。戻り値は SMF への答え
    def beforex(a1, a2)
      d = dsp_d
      if delim(d[:chr])
        return [:cont, a2] if d[:cntflg] != 0
        d[:rightx] = a2
        return chkwrd(a1, a2) if d[:qflg] != 0
        d[:cntflg] = 1
        return [:cont, a2]
      end
      notdelim(a1, a2)
    end
    def notdelim(a1, a2)
      d = dsp_d
      return [:cont, a2] if d[:cntflg].zero?
      d[:rtnc] += 1
      d[:cntflg] = 0
      return [:cont, a2] unless a2 >= 0
      d[:rtnx] = a2
      d[:firstbyte] = a1                               # FORWORD
      [:cont, a2]
    end
    def chkwrd(a1, a2)
      d = dsp_d
      return [:cont, a2] unless a2 >= 0
      return [:cont, a2] unless d[:mwrds] > 0
      d[:rtnx] = d[:mcurx]
      d[:firstbyte] = a1 + 1
      [:cont, a2]
    end

    def picktok(a2)
      d = dsp_d
      d[:firstbyte] = d[:llbd]
      litinit(a2)
      smf(d[:lstrg], d[:llbd], d[:lrbd], a2) do |c, i, _a2|   # TKPCK
        d[:chr] = c
        w = mwidth(c)
        a2 = d[:mcurx]
        a0 = a2 + w
        d[:mcurx] = a0
        next beforex(i, a2) unless d[:msex] <= a0
        next notdelim(i, a2) unless delim(d[:chr])
        d[:rightx] = a2 if d[:cntflg].zero?
        gotta
      end
      d[:rightx] = d[:mcurx] if d[:cntflg].zero?
      gotta
    end

    def gotta
      d = dsp_d; t = dsp_t
      a2 = d[:rightx] - d[:rtnx]
      backup unless a2 > 0
      d[:rtnw] = a2
      d[:rtnc] = d[:firstbyte] if d[:mwrds] != 0
      gotms
    end

    def backup
      d = dsp_d; t = dsp_t
      d[:msex] = t[:frm][X] + t[:frm][W]
      d[:msey] -= t[:in][H]
      throw :dsp_chkms, :again
    end
  end
end
