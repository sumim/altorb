# sdl_spin.rb — Spinel 版の窓: SDL2 を呼ぶ小さな C の層（ffi_source で埋め込む）
#   SDL の開発用ヘッダは要らない（使う関数をここで自分で宣言する）。libSDL2-2.0.so.0 があればよい
#   画面の描画（DCB の連鎖とカーソル）も C でする。Alto のメモリ（Integer の配列）をそのまま渡す
#   イベントは nv_poll が種類を返し、中身は nv_ev_a / nv_ev_b で受け取る
#     1 閉じる  2 キーを押した（a=スキャンコード, b=繰り返しか）  3 キーを離した
#     4 マウスが動いた（a,b=Alto の画面の座標）  5 ボタンを押した（a=Alto のボタンのビット）  6 離した
module NV
  ffi_lib ["libSDL2-2.0.so.0", "SDL2"]
  ffi_source <<~C
    #include <stdint.h>
    #include <stdio.h>
    #include <stdlib.h>
    #include <string.h>
    #include <time.h>
    extern int SDL_Init(uint32_t);
    extern void SDL_Quit(void);
    extern const char *SDL_GetError(void);
    extern int SDL_SetHint(const char *, const char *);
    extern void *SDL_CreateWindow(const char *, int, int, int, int, uint32_t);
    extern void *SDL_CreateRenderer(void *, int, uint32_t);
    extern void *SDL_CreateTexture(void *, uint32_t, int, int, int);
    extern int SDL_UpdateTexture(void *, const void *, const void *, int);
    extern int SDL_RenderClear(void *);
    extern int SDL_RenderCopy(void *, void *, const void *, const void *);
    extern void SDL_RenderPresent(void *);
    extern int SDL_PollEvent(void *);
    extern void SDL_Delay(uint32_t);
    extern void SDL_SetWindowTitle(void *, const char *);
    extern int SDL_ShowCursor(int);
    extern char *SDL_GetClipboardText(void);
    extern void SDL_free(void *);
    extern int SDL_GetModState(void);
    extern void SDL_GetWindowSize(void *, int *, int *);
    extern void SDL_DestroyTexture(void *);
    extern void SDL_DestroyRenderer(void *);
    extern void SDL_DestroyWindow(void *);
    extern int SDL_PushEvent(void *);
    extern int SDL_GetRendererInfo(void *, void *);
    extern int SDL_RenderSetLogicalSize(void *, int, int);
    extern int SDL_RenderSetIntegerScale(void *, int);
    extern void SDL_SetWindowMinimumSize(void *, int, int);
    extern int SDL_ShowMessageBox(const void *, int *);

    #define NV_W 606
    #define NV_H 808
    static void *nv_win, *nv_ren, *nv_tex;
    static uint32_t nv_px[NV_W * NV_H];
    static unsigned char nv_inv[NV_H];          /* その行の帯が白黒反転か（カーソルの色に使う） */
    static int64_t nv_a, nv_b;
    static char *nv_clip_buf;
    static char nv_date_buf[32];

    /* gpu = 0: CPU だけで描く（SDL のソフトウェア・レンダラー）。1: GPU のレンダラーを頼み、だめならソフトウェアへ */
    int64_t nv_open(int64_t scale, const char *title, int64_t gpu) {
      if (SDL_Init(0x20) != 0) { fprintf(stderr, "SDL_Init: %s\\n", SDL_GetError()); return 0; }
      SDL_SetHint("SDL_RENDER_SCALE_QUALITY", "0");
      nv_win = SDL_CreateWindow(title, 0x2FFF0000, 0x2FFF0000, NV_W * scale, NV_H * scale, 0x20);
      if (!nv_win) { fprintf(stderr, "SDL_CreateWindow: %s\\n", SDL_GetError()); return 0; }
      if (gpu) {
        nv_ren = SDL_CreateRenderer(nv_win, -1, 0x2);            /* SDL_RENDERER_ACCELERATED */
        if (!nv_ren) fprintf(stderr, "GPU renderer not available (%s); using the software renderer\\n", SDL_GetError());
      }
      if (!nv_ren) nv_ren = SDL_CreateRenderer(nv_win, -1, 0x1); /* SDL_RENDERER_SOFTWARE */
      if (!nv_ren) { fprintf(stderr, "SDL_CreateRenderer: %s\\n", SDL_GetError()); return 0; }
      nv_tex = SDL_CreateTexture(nv_ren, 0x16362004, 1, NV_W, NV_H);
      if (!nv_tex) { fprintf(stderr, "SDL_CreateTexture: %s\\n", SDL_GetError()); return 0; }
      /* 窓の大きさが変わっても（最大化・全画面も）、縦横比を保った整数倍だけで描き、余りは黒にする。
         マウスの座標も SDL が Alto の画面の座標に直す。1 倍より小さい窓にはしない */
      SDL_RenderSetLogicalSize(nv_ren, NV_W, NV_H);
      SDL_RenderSetIntegerScale(nv_ren, 1);
      SDL_SetWindowMinimumSize(nv_win, NV_W, NV_H);
      SDL_ShowCursor(0);                  /* カーソルは Alto のものを描く（WSLg では効かないことがある） */
      return 1;
    }

    /* 使っているレンダラーの名前（SDL_RendererInfo の先頭は名前へのポインタ） */
    const char *nv_renderer_name(void) {
      unsigned char info[128]; const char *name = 0;
      if (nv_ren && SDL_GetRendererInfo(nv_ren, info) == 0) memcpy(&name, info, sizeof name);
      return name ? name : "?";
    }

    /* Alto の表示: 420 から DCB をたどり、カーソル（431〜、位置 426/427）を重ねる。
       カーソルは実機（と ContrAlto）と同じく表示のデータに OR する: その行の帯の「インクの色」で描く
       （ふつうの帯なら黒、白黒反転の帯なら白）。XOR ではない */
    void nv_render(const int64_t *mem, const int64_t *vmem) {   /* vmem = ビットマップのバンク（XM） */
      const uint32_t FG = 0xFF000000u, BG = 0xFFFFFFFFu;
      int y = 0, guard = 0, last_inv = 0;
      int d = (int)mem[0420];
      while (d != 0 && y < NV_H && ++guard < 1000) {
        int w1 = (int)mem[(d + 1) & 0xFFFF], addr = (int)mem[(d + 2) & 0xFFFF], n = (int)mem[(d + 3) & 0xFFFF] * 2;
        int low = (w1 & 0x8000) != 0, inv = (w1 & 0x4000) != 0;
        int htab = (w1 >> 8) & 077, nw = w1 & 0xFF, px = low ? 2 : 1;
        last_inv = inv;
        for (int line = 0; line < n && y < NV_H; line++, y++) {
          uint32_t *row = nv_px + y * NV_W;
          nv_inv[y] = (unsigned char)inv;
          /* 反転の帯は、データのないところ（HTAB の余白・右の残り）も黒 */
          for (int x = 0; x < NV_W; x++) row[x] = inv ? FG : BG;
          if (nw == 0) continue;
          int src = (addr + (low ? line / 2 : line) * nw) & 0xFFFF;
          int x = htab * 16 * px;
          for (int k = 0; k < nw && x < NV_W; k++) {
            int word = (int)vmem[(src + k) & 0xFFFF];
            if (inv) word ^= 0xFFFF;
            for (int b = 15; b >= 0 && x < NV_W; b--) {
              uint32_t c = (word >> b) & 1 ? FG : BG;
              for (int r = 0; r < px && x < NV_W; r++) row[x++] = c;
            }
          }
        }
        d = (int)mem[d];
      }
      /* 連鎖が終わった後の行は、最後の帯の白黒のまま（ContrAlto と同じ） */
      for (; y < NV_H; y++) { nv_inv[y] = (unsigned char)last_inv; for (int x = 0; x < NV_W; x++) nv_px[y * NV_W + x] = last_inv ? FG : BG; }
      int cx = (int)mem[0426], cy = (int)mem[0427];
      if (cx >= 0x8000) cx -= 0x10000;
      if (cy >= 0x8000) cy -= 0x10000;
      for (int r = 0; r < 16; r++) {
        int word = (int)mem[0431 + r], yy = cy + r;
        if (!word || yy < 0 || yy >= NV_H) continue;
        for (int b = 0; b < 16; b++) {
          int xx = cx + b;
          if (((word >> (15 - b)) & 1) && xx >= 0 && xx < NV_W) nv_px[yy * NV_W + xx] = nv_inv[yy] ? BG : FG;
        }
      }
    }

    /* 前に出した画面と同じなら出さない（止まった画面で CPU を使わない）。窓のイベントの後は必ず出す */
    static uint32_t nv_last[NV_W * NV_H];
    static int nv_force = 1;
    static int64_t nv_shown = 0;
    int64_t nv_presented(void) { return nv_shown; }
    void nv_present(void) {
      if (!nv_force && memcmp(nv_px, nv_last, sizeof nv_px) == 0) return;
      memcpy(nv_last, nv_px, sizeof nv_px);
      nv_force = 0; nv_shown++;
      SDL_UpdateTexture(nv_tex, 0, nv_px, NV_W * 4);
      SDL_RenderClear(nv_ren);
      SDL_RenderCopy(nv_ren, nv_tex, 0, 0);
      SDL_RenderPresent(nv_ren);
    }

    int64_t nv_poll(void) {
      unsigned char ev[64];
      while (SDL_PollEvent(ev) == 1) {
        uint32_t type; memcpy(&type, ev, 4);
        if (type == 0x100) return 1;
        if (type == 0x200) { nv_force = 1; continue; }     /* SDL_WINDOWEVENT: 隠れた所が見えた・大きさが変わった */
        if (type == 0x300 || type == 0x301) {
          int32_t sc; memcpy(&sc, ev + 16, 4);
          nv_a = sc; nv_b = ev[13] != 0;
          return type == 0x300 ? 2 : 3;
        }
        if (type == 0x400) {
          int32_t x, y; memcpy(&x, ev + 20, 4); memcpy(&y, ev + 24, 4);   /* SDL が Alto の画面の座標に直している */
          nv_a = x < 0 ? 0 : x >= NV_W ? NV_W - 1 : x; nv_b = y < 0 ? 0 : y >= NV_H ? NV_H - 1 : y;
          return 4;
        }
        if (type == 0x401 || type == 0x402) {
          int b = ev[16];
          nv_a = b;                     /* SDL のボタン番号（1 左、2 中、3 右）。Alto のボタンへは altospin.rb が当てる */
          return type == 0x401 ? 5 : 6;
        }
      }
      return 0;
    }
    int64_t nv_ev_a(void) { return nv_a; }
    int64_t nv_ev_b(void) { return nv_b; }
    int64_t nv_alt_gui(void) { return (SDL_GetModState() & 0x0F00) != 0; }

    const char *nv_clipboard(void) {
      char *t = SDL_GetClipboardText();
      free(nv_clip_buf); nv_clip_buf = strdup(t ? t : "");
      if (t) SDL_free(t);
      return nv_clip_buf;
    }
    void nv_title(const char *t) { SDL_SetWindowTitle(nv_win, t); }
    void nv_delay(int64_t ms) { if (ms > 0) SDL_Delay((uint32_t)ms); }
    const char *nv_date(void) {
      time_t t = time(0); struct tm *m = localtime(&t);
      strftime(nv_date_buf, sizeof nv_date_buf, "%m/%d %H%M", m);
      return nv_date_buf;
    }
    void nv_ppm(const char *path) {          /* 試験用: いまの画面を PPM で書く */
      FILE *f = fopen(path, "wb"); if (!f) return;
      fprintf(f, "P6\\n%d %d\\n255\\n", NV_W, NV_H);
      for (int i = 0; i < NV_W * NV_H; i++) { unsigned char c[3] = { nv_px[i] >> 16, nv_px[i] >> 8, nv_px[i] }; fwrite(c, 1, 3, f); }
      fclose(f);
    }
    void nv_push_key(int64_t scan, int64_t down) {   /* 試験用: 偽の打鍵を積む */
      unsigned char ev[64]; memset(ev, 0, sizeof ev);
      uint32_t type = down ? 0x300 : 0x301; int32_t sc = (int32_t)scan;
      memcpy(ev, &type, 4); ev[12] = down ? 1 : 0; memcpy(ev + 16, &sc, 4);
      SDL_PushEvent(ev);
    }
    /* 確かめの小窓（SDL_ShowMessageBox）。b1 が "" ならボタンは b0 だけ。def は Return と Esc で選ばれる番号。
       選んだ番号を返す。小窓を出せないとき（画面のない SDL など）は -1 */
    typedef struct { uint32_t flags; int buttonid; const char *text; } nv_mbtn;
    typedef struct { uint32_t flags; void *window; const char *title; const char *message;
                     int numbuttons; const nv_mbtn *buttons; const void *colors; } nv_mbox;
    int64_t nv_ask(const char *msg, const char *b0, const char *b1, int64_t def) {
      nv_mbtn b[2] = { { def == 0 ? 3 : 0, 0, b0 }, { def == 1 ? 3 : 0, 1, b1 } };   /* 3 = Return・Esc */
      nv_mbox m = { 0x40, nv_win, "altorb", msg, b1[0] ? 2 : 1, b, 0 };             /* 0x40 = お知らせ */
      int r = -1;
      if (SDL_ShowMessageBox(&m, &r) != 0) return -1;
      return r;
    }
    void nv_close(void) {
      if (nv_tex) SDL_DestroyTexture(nv_tex);
      if (nv_ren) SDL_DestroyRenderer(nv_ren);
      if (nv_win) SDL_DestroyWindow(nv_win);
      SDL_Quit();
    }
  C
  ffi_func :nv_open, [:long, :str, :long], :long
  ffi_func :nv_renderer_name, [], :str
  ffi_func :nv_presented, [], :long
  ffi_func :nv_render, [:int_array, :int_array], :void
  ffi_func :nv_present, [], :void
  ffi_func :nv_poll, [], :long
  ffi_func :nv_ev_a, [], :long
  ffi_func :nv_ev_b, [], :long
  ffi_func :nv_alt_gui, [], :long
  ffi_func :nv_clipboard, [], :str
  ffi_func :nv_title, [:str], :void
  ffi_func :nv_delay, [:long], :void
  ffi_func :nv_date, [], :str
  ffi_func :nv_ppm, [:str], :void
  ffi_func :nv_push_key, [:long, :long], :void
  ffi_func :nv_ask, [:str, :str, :str, :long], :long
  ffi_func :nv_close, [], :void
end
