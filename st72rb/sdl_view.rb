# sdl_view.rb — Alto の画面を SDL2 の窓に出し、キーとマウスを Alto の形で受け取る薄い層
#
#   SDL2 の呼び出しは Ruby 標準の Fiddle で行う（gem は要らない。SDL2.dll / libSDL2 があればよい）
#   使う関数は窓・レンダラ・テクスチャ・イベントの十数個だけ
#
#   キーボード: PC のキーを Alto のキーの位置に写し（ContrAlto と同じ考え方）、
#               junta 後の Smalltalk の GCHAR.SR の表で 8 ビットのコードにする（CTRL は +0200）
#               ← キー＝Alto の矢印キー（Shift で ↑）、↓ キー＝LF、F1〜F3＝空きキー、F4＝LOCK、
#               F5〜F9＝5 鍵のキーセット（左端〜右端。ContrAlto と同じ）
#   マウス:     位置は画面の座標に直す。ボタンは Alto の 3 ボタン（上＝左、中＝中、下＝右）
require "fiddle"
require "fiddle/import"
require_relative "alto_display"

module SDLF
  extend Fiddle::Importer
  # where SDL2 may be: next to this file, the altorb folder above it (Windows: the SDL2.dll that comes with
  #   altorb), the current folder, then the usual places of each OS (Homebrew on Apple silicon: /opt/homebrew/lib)
  def self.candidates
    here = __dir__
    case RUBY_PLATFORM
    when /mingw|mswin|cygwin/
      [File.join(here, "SDL2.dll"), File.join(here, "..", "SDL2.dll"), File.join(Dir.pwd, "SDL2.dll"), "SDL2.dll"]
    when /darwin/ then ["libSDL2.dylib", "/opt/homebrew/lib/libSDL2.dylib", "/usr/local/lib/libSDL2.dylib",
                        "/opt/local/lib/libSDL2.dylib"]
    else ["libSDL2-2.0.so.0", "libSDL2.so"]
    end.uniq
  end

  def self.missing_message
    how = case RUBY_PLATFORM
          when /mingw|mswin|cygwin/
            "  SDL2.dll comes with altorb, in the folder above st72rb. If it is missing, get the x64 SDL2 for\n" \
            "  Windows (SDL2-2.x.x-win32-x64.zip from https://github.com/libsdl-org/SDL/releases) and put its\n" \
            "  SDL2.dll there."
          when /darwin/
            "  Install it with Homebrew:  brew install sdl2"
          else
            "  Install it with your package manager, e.g.\n" \
            "    Debian, Ubuntu, WSL:  sudo apt install libsdl2-2.0-0\n" \
            "    Fedora:               sudo dnf install SDL2\n" \
            "    Arch:                 sudo pacman -S sdl2"
          end
    "st72rb: SDL2 was not found; it is needed for the window.\n#{how}\n" \
      "  Without a window (no SDL2 needed): ruby run_st72.rb VMEM ALLDEFS st8.al --headless ..."
  end

  def self.open(path = nil)
    tried = path ? [path] : candidates
    loaded = tried.find do |p|
      dlload p
      true
    rescue Fiddle::DLError
      false
    end
    abort missing_message unless loaded
    extern "int SDL_Init(unsigned int)"
    extern "void SDL_Quit()"
    extern "const char* SDL_GetError()"
    extern "int SDL_SetHint(const char*, const char*)"
    extern "void* SDL_CreateWindow(const char*, int, int, int, int, unsigned int)"
    extern "void* SDL_CreateRenderer(void*, int, unsigned int)"
    extern "void* SDL_CreateTexture(void*, unsigned int, int, int, int)"
    extern "int SDL_UpdateTexture(void*, void*, void*, int)"
    extern "int SDL_RenderClear(void*)"
    extern "int SDL_RenderCopy(void*, void*, void*, void*)"
    extern "void SDL_RenderPresent(void*)"
    extern "int SDL_PollEvent(void*)"
    extern "void SDL_Delay(unsigned int)"
    extern "unsigned int SDL_GetTicks()"
    extern "void SDL_DestroyTexture(void*)"
    extern "void SDL_DestroyRenderer(void*)"
    extern "void SDL_DestroyWindow(void*)"
    extern "void SDL_SetWindowTitle(void*, const char*)"
    extern "int SDL_ShowCursor(int)"
    extern "void* SDL_GetClipboardText()"
    extern "void SDL_free(void*)"
    extern "int SDL_GetModState()"
    extern "int SDL_SetClipboardText(const char*)"
    extern "void SDL_GetWindowSize(void*, void*, void*)"
    extern "int SDL_RenderSetLogicalSize(void*, int, int)"
    extern "int SDL_RenderSetIntegerScale(void*, int)"
    extern "void SDL_SetWindowMinimumSize(void*, int, int)"
    extern "void* SDL_CreateCursor(void*, void*, int, int, int, int)"
    extern "void* SDL_CreateRGBSurfaceWithFormat(unsigned int, int, int, int, unsigned int)"
    extern "void* SDL_CreateColorCursor(void*, int, int)"
    extern "void SDL_SetCursor(void*)"
    extern "void SDL_FreeSurface(void*)"
    extern "int SDL_GetRendererInfo(void*, void*)"
  end
  INIT_VIDEO = 0x20
  WINDOWPOS_CENTERED = 0x2FFF0000
  WINDOW_RESIZABLE = 0x20
  PIXELFORMAT_ARGB8888 = 0x16362004
  TEXTUREACCESS_STREAMING = 1
  QUIT = 0x100; WINDOWEVENT = 0x200; KEYDOWN = 0x300; KEYUP = 0x301
  RENDERER_SOFTWARE = 0x1; RENDERER_ACCELERATED = 0x2
  MOUSEMOTION = 0x400; MOUSEBUTTONDOWN = 0x401; MOUSEBUTTONUP = 0x402
end

# GCHAR.SR の表を、Alto のキーの名前ごとに（Shift なし, Shift あり）で持つ
module AltoKeys
  TABLE = {
    "5" => [0o65, 0o45], "4" => [0o64, 0o44], "6" => [0o66, 0o176], "7" => [0o67, 0o46],
    "0" => [0o60, 0o51], "-" => [0o55, 0o140], "/" => [0o57, 0o77], "\\" => [0o134, 0o174],
    "LF" => [0o12, 0o22], "BS" => [0o10, 0o20], "3" => [0o63, 0o43], "2" => [0o62, 0o100],
    "9" => [0o71, 0o50], "," => [0o54, 0o74], "'" => [0o47, 0o42], "]" => [0o135, 0o175],
    "MIDDLE" => [0o34, 0o35], "TOP" => [0o36, 0o37], "1" => [0o61, 0o41], "ESC" => [0o33, 0o23],
    "TAB" => [0o11, 0o21], "." => [0o56, 0o76], ";" => [0o73, 0o72], "RETURN" => [0o15, 0o25],
    "ARROW" => [0o137, 0o136], "DEL" => [0o177, 0o27], "8" => [0o70, 0o52], "SPACE" => [0o40, 0o30],
    "[" => [0o133, 0o173], "=" => [0o75, 0o53], "BOTTOM" => [0o31, 0o32]
  }
  ("a".."z").each { |c| TABLE[c] = [c.ord, c.upcase.ord] }

  # SDL のスキャンコード（USB HID の位置）→ Alto のキー
  SCAN = {}
  ("a".."z").each_with_index { |c, i| SCAN[4 + i] = c }
  %w[1 2 3 4 5 6 7 8 9 0].each_with_index { |c, i| SCAN[30 + i] = c }
  SCAN.merge!(40 => "RETURN", 41 => "ESC", 42 => "BS", 43 => "TAB", 44 => "SPACE", 45 => "-", 46 => "=",
              47 => "[", 48 => "]", 49 => "\\", 51 => ";", 52 => "'", 54 => ",", 55 => ".", 56 => "/",
              76 => "DEL", 80 => "ARROW", 81 => "LF", 58 => "TOP", 59 => "MIDDLE", 60 => "BOTTOM",
              135 => "\\", 137 => "\\", 50 => "]")
  LOCK_SCAN = [61, 57]                 # F4 と Caps Lock を LOCK に
  KEYSET_SCAN = { 62 => 0o200, 63 => 0o100, 64 => 0o40, 65 => 0o20, 66 => 0o10 }   # F5〜F9 = キーセット（左端〜右端）
  SHIFT_SCAN = [225, 229]; CTRL_SCAN = [224, 228]
  ALT_SCAN = [226, 230]; GUI_SCAN = [227, 231]    # Alto にないキー。貼り付けの合図だけに使う
  V_SCAN = 25; INSERT_SCAN = 73; C_SCAN = 6; X_SCAN = 27

  # GCHAR と同じく、押した瞬間に 8 ビットのコードを返す（CTRL は +0200、LOCK は英字だけ大文字）
  def self.code(key, shift:, ctrl:, lock:)
    pair = TABLE[key] or return nil
    c = shift ? pair[1] : pair[0]
    c -= 0o40 if lock && !shift && key =~ /\A[a-z]\z/
    ctrl ? c + 0o200 : c
  end
end

class SDLView
  attr_reader :mouse_x, :mouse_y, :buttons, :keyset
  attr_accessor :on_paste                # 文字列 → GCHAR のコードの配列（VM の paste_codes）
  attr_accessor :on_capture              # 写し取りの開始（true）と終わり（false）

  #   gpu: false = CPU だけで描く（SDL のソフトウェア・レンダラー。既定）、true = GPU のレンダラーを頼む（だめならソフトウェア）
  def initialize(bitmap, scale: 1, title: "Smalltalk-72", lib: nil, gpu: false)
    SDLF.open(lib)
    raise "SDL_Init: #{SDLF.SDL_GetError}" unless SDLF.SDL_Init(SDLF::INIT_VIDEO).zero?
    SDLF.SDL_SetHint("SDL_RENDER_SCALE_QUALITY", "0")
    @bm = bitmap; @scale = scale; @title = title
    @win = SDLF.SDL_CreateWindow(title, SDLF::WINDOWPOS_CENTERED, SDLF::WINDOWPOS_CENTERED,
                                 bitmap.width * scale, bitmap.height * scale, SDLF::WINDOW_RESIZABLE)
    raise "SDL_CreateWindow: #{SDLF.SDL_GetError}" if @win.null?
    if gpu
      @ren = SDLF.SDL_CreateRenderer(@win, -1, SDLF::RENDERER_ACCELERATED)
      warn "GPU renderer not available (#{SDLF.SDL_GetError}); using the software renderer" if @ren.null?
    end
    @ren = SDLF.SDL_CreateRenderer(@win, -1, SDLF::RENDERER_SOFTWARE) if @ren.nil? || @ren.null?
    raise "SDL_CreateRenderer: #{SDLF.SDL_GetError}" if @ren.null?
    @force = true; @last = nil; @presented = 0
    @tex = SDLF.SDL_CreateTexture(@ren, SDLF::PIXELFORMAT_ARGB8888, SDLF::TEXTUREACCESS_STREAMING,
                                  bitmap.width, bitmap.height)
    raise "SDL_CreateTexture: #{SDLF.SDL_GetError}" if @tex.null?
    # 窓の大きさが変わっても（最大化・全画面も）、Alto の画面は縦横比を保った整数倍だけで描き、余りは黒にする。
    # マウスの座標も SDL が Alto の画面の座標に直す。1 倍より小さい窓にはしない
    SDLF.SDL_RenderSetLogicalSize(@ren, bitmap.width, bitmap.height)
    SDLF.SDL_RenderSetIntegerScale(@ren, 1)
    SDLF.SDL_SetWindowMinimumSize(@win, bitmap.width, bitmap.height)
    @ev = Fiddle::Pointer.malloc(64, Fiddle::RUBY_FREE)
    @keys = []                         # GCHAR のコードの待ち行列（Smalltalk の QUEUE に当たる）
    @shift = @ctrl = @lock = false
    @mouse_x = @mouse_y = 0; @buttons = 0; @keyset = 0
    @quit = false
  end

  def quit? = @quit
  attr_reader :presented

  # 使っているレンダラーの名前（SDL_RendererInfo の先頭は名前へのポインタ）
  def renderer_name
    info = Fiddle::Pointer.malloc(128, Fiddle::RUBY_FREE)
    return "?" unless SDLF.SDL_GetRendererInfo(@ren, info).zero?
    Fiddle::Pointer.new(info[0, Fiddle::SIZEOF_VOIDP].unpack1("J")).to_s
  end

  # ホストのマウスカーソルの隠し方（WSLg では SDL_ShowCursor(0) が効かないことがあるため）
  #   :hide（既定）SDL_ShowCursor(0) / :blank 透明なカーソル画像 / :faint ほぼ透明な 1 画素（アルファ 1）
  #   :dot 黒い 1 画素の点 / :show 隠さない
  HOST_CURSORS = %i[hide blank faint dot show]
  def host_cursor(mode)
    cur = case mode
          when :blank then SDLF.SDL_CreateCursor([0].pack("C"), [0].pack("C"), 8, 1, 0, 0)
          when :dot then SDLF.SDL_CreateCursor([0x80].pack("C"), [0x80].pack("C"), 8, 1, 0, 0)
          when :faint
            sf = SDLF.SDL_CreateRGBSurfaceWithFormat(0, 1, 1, 32, SDLF::PIXELFORMAT_ARGB8888)
            unless sf.null?
              pix = Fiddle::Pointer.new(sf[32, Fiddle::SIZEOF_VOIDP].unpack1("J"))   # SDL_Surface.pixels
              pix[0, 4] = [0x01000000].pack("L")
              c = SDLF.SDL_CreateColorCursor(sf, 0, 0); SDLF.SDL_FreeSurface(sf); c
            end
          when :show then SDLF.SDL_ShowCursor(1); return
          else SDLF.SDL_ShowCursor(0); return
          end
    if cur && !cur.null? then SDLF.SDL_SetCursor(cur); SDLF.SDL_ShowCursor(1)
    else warn "cursor: #{SDLF.SDL_GetError}"; SDLF.SDL_ShowCursor(0)
    end
  end

  def present = show_pixels(@bm.to_argb)

  # 画面を出す。前に出したものと同じなら出さない（止まった画面で CPU を使わない）。窓のイベントの後は必ず出す
  def show_pixels(px)
    return if !@force && px == @last
    @last = px; @force = false; @presented += 1
    SDLF.SDL_UpdateTexture(@tex, nil, px, @bm.width * 4)
    SDLF.SDL_RenderClear(@ren)
    SDLF.SDL_RenderCopy(@ren, @tex, nil, nil)     # 整数倍（最近傍）で、窓の中央に
    SDLF.SDL_RenderPresent(@ren)
  end

  # イベントを処理し、キーのコードを待ち行列に積む
  def poll
    handle(@ev[0, 64]) while SDLF.SDL_PollEvent(@ev) == 1
  end

  # SDL_Event（64 バイト）を 1 つ処理する。試験では偽のイベントをここへ直接渡す
  def handle(ev)
    begin
      type = ev[0, 4].unpack1("L")
      case type
      when SDLF::QUIT then @quit = true
      when SDLF::WINDOWEVENT then @force = true      # 隠れた所が見えた・大きさが変わった: 次は必ず出す
      when SDLF::KEYDOWN, SDLF::KEYUP
        scan = ev[16, 4].unpack1("l"); down = type == SDLF::KEYDOWN
        repeat = ev[13, 1].unpack1("C") != 0
        if AltoKeys::SHIFT_SCAN.include?(scan) then @shift = down
        elsif AltoKeys::CTRL_SCAN.include?(scan) then @ctrl = down
        elsif AltoKeys::LOCK_SCAN.include?(scan) then @lock = !@lock if down && !repeat
        elsif (bit = AltoKeys::KEYSET_SCAN[scan])   # F5〜F9 = キーセット（177030 で読む）
          @keyset = down ? (@keyset | bit) : (@keyset & ~bit) unless repeat
        elsif (AltoKeys::ALT_SCAN + AltoKeys::GUI_SCAN).include?(scan)   # Alto にないキー
        elsif down && ((scan == AltoKeys::V_SCAN && alt_or_gui?) || (scan == AltoKeys::INSERT_SCAN && @shift))
          paste unless repeat
        elsif down && !repeat && alt_or_gui? && (scan == AltoKeys::C_SCAN || scan == AltoKeys::X_SCAN)
          capture(scan == AltoKeys::C_SCAN)
        elsif alt_or_gui?                        # Alt・Cmd との組み合わせは Alto へ送らない
        elsif down && (k = AltoKeys::SCAN[scan])
          c = AltoKeys.code(k, shift: @shift, ctrl: @ctrl, lock: @lock)
          if c == 0o33 || c == 0o223 then @interrupt = true   # ESC（ATTN）と Ctrl+Shift+ESC は割り込み
          elsif c then @keys << c
          end
        end
      when SDLF::MOUSEMOTION
        @mouse_x, @mouse_y = ev[20, 8].unpack("l2")   # SDL が Alto の画面の座標に直している
      when SDLF::MOUSEBUTTONDOWN, SDLF::MOUSEBUTTONUP
        b = { 1 => 4, 2 => 1, 3 => 2 }[ev[16, 1].unpack1("C")] || 0   # 上(4) 中(1) 下(2)
        type == SDLF::MOUSEBUTTONDOWN ? @buttons |= b : @buttons &= ~b
      end
    end
  end

  # Alt か Cmd/Win が押されているか。押しっぱなしの記録がずれないよう、その都度 SDL に尋ねる
  KMOD_ALT_GUI = 0x0300 | 0x0C00
  def alt_or_gui? = (SDLF.SDL_GetModState & KMOD_ALT_GUI) != 0

  # クリップボードの文字列を取り、打鍵として待ち行列の後ろへ足す（SDL が OS ごとの違いを吸収する）
  def paste
    ptr = SDLF.SDL_GetClipboardText
    return if ptr.null?
    text = ptr.to_s.force_encoding("UTF-8")
    SDLF.SDL_free(ptr)
    codes = @on_paste ? @on_paste.call(text) : text.bytes
    @keys.concat(codes)
  end

  def set_clipboard(text) = SDLF.SDL_SetClipboardText(text.encode("UTF-8"))

  # 写し取りの開始と終わり。続いているあいだは窓の題に出す
  def capture(on)
    @on_capture&.call(on)
    SDLF.SDL_SetWindowTitle(@win, on ? "#{@title}  - capturing text (Alt+X: stop)" : @title)
  end

  # ESC が押されていたら true を返して印を消す
  def take_interrupt
    hit = @interrupt
    @interrupt = false
    hit
  end

  def key_ready? = !@keys.empty?
  def next_key = @keys.shift

  def close
    SDLF.SDL_DestroyTexture(@tex); SDLF.SDL_DestroyRenderer(@ren); SDLF.SDL_DestroyWindow(@win)
    SDLF.SDL_Quit
  end
end

# 試運転: 窓を開き、ST8.AL で文字を出す。打鍵すると GCHAR のコードの文字が出る（CTRL 付きは 8 進で）
if __FILE__ == $0
  font = AlFont.load(ARGV[0] || "st8.al")
  bm = AltoBitmap.new
  view = SDLView.new(bm, scale: (ENV["SCALE"] || 1).to_i)
  x = 16; y = 16
  font.draw_string(bm, "SDL2 + ST8.AL  -- type here; close the window to quit".b.bytes, x, y)
  y += 2 * font.height; x = 16
  frames = 0; limit = (ENV["FRAMES"] || 0).to_i
  if (t = ENV["TESTKEYS"])                     # 例: "s:44 a:4 ..." を偽の打鍵として流す（s: は Shift 付き）
    kd = ->(sc, down) { [down ? SDLF::KEYDOWN : SDLF::KEYUP, 0, 0, down ? 1 : 0, 0, 0, 0, sc].pack("LLLCCCCl") + "\0" * 44 }
    t.split.each do |k|
      sh = k.start_with?("s:"); sc = k.sub("s:", "").to_i
      view.handle(kd.(225, true)) if sh
      view.handle(kd.(sc, true)); view.handle(kd.(sc, false))
      view.handle(kd.(225, false)) if sh
    end
    view.handle([SDLF::MOUSEMOTION, 0, 0, 0, 0, 200, 300].pack("LLLLLll") + "\0" * 36)
  end
  until view.quit?
    view.poll
    while view.key_ready?
      c = view.next_key
      if c >= 0o200 then x = font.draw_string(bm, "^#{(c - 0o200).to_s(8)}".b.bytes, x, y)
      elsif c == 0o15 then x = 16; y += font.height
      else x += font.draw(bm, c, x, y)
      end
      (x = 16; y += font.height) if x > bm.width - 24
    end
    # マウスの位置と押しているボタンを右下に
    bm.fill_rect(380, 780, 220, 16, false)
    font.draw_string(bm, "mouse #{view.mouse_x} #{view.mouse_y} b#{view.buttons}".b.bytes, 384, 781)
    view.present
    bm.to_png(ENV["PNG"], 1) if ENV["PNG"] && frames == limit - 1
    SDLF.SDL_Delay(16)
    frames += 1
    break if limit > 0 && frames >= limit
  end
  view.close
  puts "Done (#{frames} frames)"
end
