# alto_view.rb — altorb の SDL 窓: Alto の画面（606×808）を出し、PC のキーを Alto のキーの位置へそのまま押す
#   キーの解釈は本物の SMALLTALK（と OS）が自分でする。こちらは押した・離したを 177034-7 に写すだけ
require_relative "sdl_view"
require_relative "alto_kbd"
require_relative "alto_text"     # 貼り付けで UTF-8 の記号を Alto の文字に戻す

class AltoView < SDLView
  # SDL のスキャンコード → AltoKbd::K のキー
  SCAN = {}
  ("a".."z").each_with_index { |c, i| SCAN[4 + i] = c }
  %w[1 2 3 4 5 6 7 8 9 0].each_with_index { |c, i| SCAN[30 + i] = c }
  SCAN.merge!(40 => :return, 88 => :return, 41 => :esc, 42 => :bs, 43 => :tab, 44 => " ", 45 => "-", 46 => "=",
              47 => "[", 48 => "]", 49 => "\\", 50 => "]", 135 => "\\", 137 => "\\", 51 => ";", 52 => "'",
              54 => ",", 55 => ".", 56 => "/", 76 => :del, 80 => :arrow, 81 => :lf,
              58 => :blank_top, 59 => :blank_middle, 60 => :blank_bottom,
              225 => :lshift, 229 => :rshift, 224 => :ctrl, 228 => :ctrl)
  LOCK_SCAN = [57, 61]                 # Caps Lock と F4 を LOCK（押すたびに入れ・切り）
  F12 = 69
  F11 = 68
  KEYSET = { 62 => 0o200, 63 => 0o100, 64 => 0o40, 65 => 0o20, 66 => 0o10 }   # F5〜F9 = キーセット（左端〜右端）

  attr_accessor :on_snapshot, :on_throttle
  # busy: --cmd などの自動入力が残っているあいだは真。押す側のキーとボタン、マウスの移動を受け付けない
  #   （離す側は通すので、押したままのキーが残らない）
  attr_accessor :busy
  # SDL のボタン番号（1 左、2 中、3 右）→ Alto のボタン（4 赤、1 黄、2 青）。既定は 左＝赤、右＝黄、中＝青で、
  #   いまのマウスの「右クリックでメニュー」に近い。:alto は Alto の並び（左＝赤、中＝黄、右＝青）
  BUTTONS = { std: { 1 => 4, 3 => 1, 2 => 2 }, alto: { 1 => 4, 2 => 1, 3 => 2 } }

  def initialize(alto, typist, scale: 1, title: "altorb - Smalltalk-72", lib: nil, gpu: false, buttons: :std)
    @alto = alto; @typist = typist
    @bmap = BUTTONS.fetch(buttons); @held = {}; @busy = false
    super(AltoBitmap.new(Alto::DISP_W, Alto::DISP_H), scale: scale, title: title, lib: lib, gpu: gpu)
    SDLF.SDL_ShowCursor(0)             # カーソルは Alto のものを描く（WSLg では効かないことがある）
  end

  def present = show_pixels(@alto.render_argb)

  # キーの変化は Alto の待ち行列へ（押した順を保ち、SMALLTALK-72 の GCHAR が受け取ってから次を出す。
  #   押してすぐ離しても、少なくとも KEY_HOLD フィールドは押されて見える。alto.rb の説明）
  def key(k, down)
    w, m = AltoKbd::K[k]
    @alto.key_change(w, m, down)
  end
  def press(k) = key(k, true)
  def release(k) = key(k, false)
  def tick_keys = nil                  # 互換（時機は Alto の待ち行列が決める）

  def handle(ev)
    type = ev[0, 4].unpack1("L")
    case type
    when SDLF::QUIT then @quit = true
    when SDLF::WINDOWEVENT then @force = true
    when SDLF::KEYDOWN, SDLF::KEYUP
      scan = ev[16, 4].unpack1("l"); down = type == SDLF::KEYDOWN
      repeat = ev[13, 1].unpack1("C") != 0
      if down && @busy && scan != F11 && scan != F12
      elsif (AltoKeys::ALT_SCAN + AltoKeys::GUI_SCAN).include?(scan)
      elsif down && ((scan == AltoKeys::V_SCAN && alt_or_gui?) || (scan == AltoKeys::INSERT_SCAN && shift_held?))
        paste unless repeat
      elsif down && !repeat && alt_or_gui? && (scan == AltoKeys::C_SCAN || scan == AltoKeys::X_SCAN)
        @on_capture&.call(scan == AltoKeys::C_SCAN)   # SMALLTALK-72 の写し取り（Alt+C で始め、Alt+X でやめる）
      elsif alt_or_gui?
      elsif scan == F12
        @on_snapshot&.call if down && !repeat
      elsif scan == F11
        @on_throttle&.call if down && !repeat
      elsif (bit = KEYSET[scan])
        @alto.keyset = down ? (@alto.keyset | bit) : (@alto.keyset & ~bit) unless repeat
      elsif LOCK_SCAN.include?(scan)
        if down && !repeat
          @lock = !@lock; key(:lock, @lock)
        end
      elsif (k = SCAN[scan])
        (down ? press(k) : release(k)) unless repeat
      end
    when SDLF::MOUSEMOTION
      return if @busy
      x, y = ev[20, 8].unpack("l2")      # SDL が Alto の画面の座標に直している（SDL_RenderSetLogicalSize）
      @alto.host_mouse_to(x.clamp(0, Alto::DISP_W - 1), y.clamp(0, Alto::DISP_H - 1))
    when SDLF::MOUSEBUTTONDOWN, SDLF::MOUSEBUTTONUP
      sb = ev[16, 1].unpack1("C")
      if type == SDLF::MOUSEBUTTONDOWN
        return if @busy
        # 中ボタンのないマウス向けに、Alt（Mac は Cmd）を押しながらの右クリックを中ボタンとする
        sb = 2 if sb == 3 && alt_or_gui?
        b = @held[sb] = @bmap[sb] || 0       # 離すときは、押したときに立てたビットを下ろす
        @alto.mouse_buttons |= b
      else
        @alto.mouse_buttons &= ~(@held.delete(sb) || 0)
      end
    end
  end

  def title=(t)
    SDLF.SDL_SetWindowTitle(@win, t)
  end

  def shift_held? = (@alto.keys[2] & 0x0040) != 0 || (@alto.keys[3] & 0x0008) != 0

  # クリップボードの文を、Alto のキーを順に押して打ち込む（UTF-8 の記号は Alto の文字に戻す）
  def paste
    ptr = SDLF.SDL_GetClipboardText
    return if ptr.null?
    text = ptr.to_s.force_encoding("UTF-8"); SDLF.SDL_free(ptr)
    bad = []
    bytes = AltoText.from_disp_file(text.scrub("~"), bad).bytes
    warn "Paste: characters not in the Alto character set, typed as ~: #{bad.uniq.join(' ')}" unless bad.empty?
    # 全角の ！（doit。画面の字は 036）は、それを出す LF キーで打つ（alto_typist.rb の TO_ALTO と同じ）
    #   その直後の改行は打たない（doit で行が改まる）
    codes = []
    bytes.each { |c| next if c.zero? || c == 0o24 || (c == 13 && codes.last == 10); codes << (c == 0o36 ? 10 : c) }
    codes = Kbd.st72_codes(codes) if @alto.st72_queue_used >= 0
    codes = Kbd.st76_codes(text.scrub("~")) if @alto.st76?    # Smalltalk-76 の記号（↪ ◦ ⇑ など）は別の表
    @typist.type_codes(codes)
  end
end

