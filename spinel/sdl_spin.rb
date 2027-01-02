# sdl_spin.rb — Spinel 版の窓: SDL2 を呼ぶ小さな C の層（ffi_source で埋め込む）
#   SDL の開発用ヘッダは要らない（使う関数をここで自分で宣言する）。libSDL2-2.0.so.0 があればよい
#   画面の描画（DCB の連鎖とカーソル）も C でする。Alto のメモリ（Integer の配列）をそのまま渡す
#   イベントは nv_poll が種類を返し、中身は nv_ev_a / nv_ev_b で受け取る
#   Android では、タッチ操作（タッチパッド・タップのボタン・ピンチ・下の帯のボタン）もここで読み、マウスの出来事にして返す
#     7 帯のボタン（a=1 貼り付け、a=2 写し取りの始め・終わり、a=3 保存（F12）、a=4 速さの切り替え（F11））
#     8 画面のキーボード（a = キーの番号、b = 1 押す / 0 離す。キーの名前は nv_kb_name）
#     9 戻るボタン（終えるか尋ねる）、10 アプリが裏に回る（ディスクの変更を書き戻しておく）
#     11 右上のメニューの Quit・起動し直し（尋ねずに終える）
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
    extern int SDL_SetClipboardText(const char *);
    extern int SDL_ShowSimpleMessageBox(uint32_t, const char *, const char *, void *);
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
    extern uint32_t SDL_GetTicks(void);
    extern int SDL_GetRendererOutputSize(void *, int *, int *);
    extern int SDL_SetRenderDrawColor(void *, uint8_t, uint8_t, uint8_t, uint8_t);
    extern int SDL_RenderFillRect(void *, const void *);
    extern int SDL_SetTextureBlendMode(void *, int);
    extern int SDL_SetTextureColorMod(void *, uint8_t, uint8_t, uint8_t);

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
    #ifdef __ANDROID__
      SDL_SetHint("SDL_TOUCH_MOUSE_EVENTS", "0");   /* タッチを左クリックに変えない（下の tp_ が読む） */
      SDL_SetHint("SDL_MOUSE_TOUCH_EVENTS", "0");   /* つないだマウスはマウスのまま */
      SDL_SetHint("SDL_ANDROID_TRAP_BACK_BUTTON", "1");   /* 戻るボタンで勝手に閉じない（下の出来事 9 で尋ねる） */
    #endif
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
    #ifndef __ANDROID__
      SDL_RenderSetLogicalSize(nv_ren, NV_W, NV_H);
      SDL_RenderSetIntegerScale(nv_ren, 1);
      SDL_SetWindowMinimumSize(nv_win, NV_W, NV_H);
    #endif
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


    static int nv_cap_on;                    /* 写し取り中（nv_capturing） */
    #ifdef __ANDROID__
    #include <jni.h>
    extern void *SDL_AndroidGetJNIEnv(void);
    extern void *SDL_AndroidGetActivity(void);
    extern int SDL_SetRenderDrawBlendMode(void *, int);
    /* AltoActivity（Java）の引数なしのメソッドを呼ぶ。sig は "()V" か "()I" */
    static int nv_java(const char *name, const char *sig) {
      JNIEnv *env = (JNIEnv *)SDL_AndroidGetJNIEnv();
      jobject act = (jobject)SDL_AndroidGetActivity();
      if (!env || !act) return 0;
      jclass c = (*env)->GetObjectClass(env, act);
      jmethodID m = (*env)->GetMethodID(env, c, name, sig);
      int r = 0;
      if (m) { if (sig[2] == 'I') r = (*env)->CallIntMethod(env, act, m); else (*env)->CallVoidMethod(env, act, m); }
      if ((*env)->ExceptionCheck(env)) { (*env)->ExceptionClear(env); r = 0; }
      (*env)->DeleteLocalRef(env, c); (*env)->DeleteLocalRef(env, act);
      return r;
    }
    /* ---- Android: タッチ操作 ----------------------------------------------------------
       一本指はタッチパッド（相対移動）、二本指は表示の拡大・移動。
       ボタン: タップの回数で選ぶ（1 赤、2 黄、3 青）。最後のタッチで指を離さずにいると、そのボタンを押したまま。
         1 本目のタッチ: すぐ動かせばカーソルの移動だけ。動かさずに TP_HOLD ms 押さえると赤を押す（そのまま動かせばドラッグ）
         2・3 本目（前のタップから TP_GAP ms 以内）: 動かすか押さえるかで、すぐ黄・青を押す
         タップだけなら、次のタップが来ないと分かった時（TP_GAP ms 後）にクリック。3 回目はすぐ
       二本指: ピンチで倍率、動かすと表示の位置。二本指で 2 回続けてタップすると、画面に合う大きさに戻す
         ただしタップの操作でボタンを押したままドラッグしているときは、二本目の指はピンチにせず持ち替えに使う:
         どちらの指を動かしてもカーソルが動き、一本目を離せば二本目でそのままドラッグを続けられる（画面の端に着いたときなど）
       作ったマウスの出来事は nv_poll が出来事 4・5・6 として返す（ボタンは SDL の番号: 1 赤、3 黄、2 青） */
    #define TP_HOLD 300
    #define TP_GAP 250
    #define TP_CLICK 80                      /* クリックで押しておく時間 */
    static float vs, vx, vy;                 /* 表示: 倍率（画面の点 / Alto の点）と左上の位置（画面の点） */
    static int vw, vh;                       /* 画面の大きさ */
    static float vfit;
    static int view_changed = 1;
    static int bar_h;                        /* 下の帯（ボタン）の高さ */
    static int kb_on, kb_h;                  /* 画面のキーボード（下で使う） */
    static int area_h;                       /* 表示に使える高さ（帯とキーボードを除く） */
    static void view_clamp(void) {
      int w = 0, h = 0;
      SDL_GetRendererOutputSize(nv_ren, &w, &h);
      if (w <= 0 || h <= 0) return;
      bar_h = (int)(h * 0.15f); if (bar_h > w / 3) bar_h = w / 3;
      if (w != vw || h != vh) { vw = w; vh = h; vfit = 0; view_changed = 1; }
      kb_h = kb_on ? (int)(vw / 17.25f * 1.1f * 5) : 0;
      if (kb_h > (vh - bar_h) / 2) kb_h = (vh - bar_h) / 2;
      int ah = area_h = vh - bar_h - kb_h;   /* 表示に使える高さ */
      float fit = (float)vw / NV_W < (float)ah / NV_H ? (float)vw / NV_W : (float)ah / NV_H;
      if (vfit == 0 || vs < fit) { vs = fit; vx = (vw - NV_W * vs) / 2; vy = (ah - NV_H * vs) / 2; }
      vfit = fit;
      if (vs > fit * 12) vs = fit * 12;
      float iw = NV_W * vs, ih = NV_H * vs;
      if (iw <= vw) vx = (vw - iw) / 2; else { if (vx > 0) vx = 0; if (vx < vw - iw) vx = vw - iw; }
      if (ih <= ah) vy = (ah - ih) / 2; else { if (vy > 0) vy = 0; if (vy < ah - ih) vy = ah - ih; }
    }

    typedef struct { int k; int64_t a, b; } tp_ev;
    static tp_ev tp_q[64];
    static int tp_qh, tp_qt;
    static void tp_push(int k, int64_t a, int64_t b) {
      int n = (tp_qt + 1) % 64; if (n == tp_qh) return;
      tp_q[tp_qt].k = k; tp_q[tp_qt].a = a; tp_q[tp_qt].b = b; tp_qt = n;
    }
    static const int tp_sdl[4] = { 0, 1, 3, 2 };   /* 1 赤 2 黄 3 青 → SDL のボタン番号 */
    static uint32_t tp_rel_at[4];                 /* クリックを離す時刻（0 = なし） */
    static int tp_down_btn[4];                    /* タップの操作で押している */
    static int btn_hold[4];                       /* 押している数（タップの操作と画面のボタン） */
    static void hold(int c, int on) {
      if (on) { if (btn_hold[c]++ == 0) tp_push(5, tp_sdl[c], 0); }
      else if (btn_hold[c] > 0 && --btn_hold[c] == 0) tp_push(6, tp_sdl[c], 0);
      view_changed = 1;                           /* ボタンの絵を描き直す */
    }
    static void tp_press(int c) { if (c < 1) return; if (c > 3) c = 3; if (!tp_down_btn[c]) { tp_down_btn[c] = 1; hold(c, 1); } }
    static void tp_release(int c) { if (c < 1) return; if (c > 3) c = 3; if (tp_down_btn[c]) { tp_down_btn[c] = 0; hold(c, 0); } tp_rel_at[c] = 0; }
    static void tp_click(int c, uint32_t now) { if (c > 3) c = 3; tp_press(c); tp_rel_at[c] = now + TP_CLICK; if (!tp_rel_at[c]) tp_rel_at[c] = 1; }

    static float px = NV_W / 2, py = NV_H / 2;     /* カーソルの位置（Alto の点） */
    static void tp_move(float dx, float dy) {      /* 画面の点で動かす: 見えている表示の上で指と同じだけ */
      px += dx / vs; py += dy / vs;
      if (px < 0) px = 0; if (px > NV_W - 1) px = NV_W - 1;
      if (py < 0) py = 0; if (py > NV_H - 1) py = NV_H - 1;
      /* 拡大していてカーソルが表示の外に出そうなら、表示を寄せる */
      float m = 24, sx = vx + px * vs, sy = vy + py * vs;
      if (sx < m) vx += m - sx; else if (sx > vw - m) vx -= sx - (vw - m);
      if (sy < m) vy += m - sy; else if (sy > area_h - m) vy -= sy - (area_h - m);
      view_clamp(); view_changed = 1;
      tp_push(4, (int64_t)px, (int64_t)py);
    }


    static const unsigned char kb_font[97][13] = {   /* 6x13B（X11 misc-fixed、public domain）の 0x20〜0x7E、続けて ← と ↑ */
      {0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x00,0x0C,0x00,0x00},
      {0x00,0x00,0x36,0x36,0x36,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x00,0x1E,0x1E,0x3F,0x1E,0x3F,0x1E,0x1E,0x00,0x00,0x00},
      {0x00,0x00,0x00,0x0C,0x1E,0x3C,0x1E,0x0F,0x1E,0x0C,0x00,0x00,0x00},
      {0x00,0x00,0x1B,0x3F,0x1E,0x06,0x0C,0x18,0x1E,0x3F,0x36,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x18,0x3C,0x3C,0x18,0x3F,0x36,0x1F,0x00,0x00},
      {0x00,0x00,0x0C,0x0C,0x0C,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00},
      {0x00,0x06,0x0C,0x0C,0x18,0x18,0x18,0x18,0x18,0x0C,0x0C,0x06,0x00},
      {0x00,0x18,0x0C,0x0C,0x06,0x06,0x06,0x06,0x06,0x0C,0x0C,0x18,0x00},
      {0x00,0x00,0x00,0x00,0x33,0x1E,0x3F,0x1E,0x33,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x0C,0x0C,0x3F,0x0C,0x0C,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x0E,0x0C,0x18,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x00,0x3F,0x00,0x00,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x0C,0x1E,0x0C,0x00},
      {0x00,0x00,0x03,0x03,0x06,0x06,0x0C,0x18,0x18,0x30,0x30,0x00,0x00},
      {0x00,0x00,0x0C,0x1E,0x33,0x33,0x33,0x33,0x33,0x1E,0x0C,0x00,0x00},
      {0x00,0x00,0x0C,0x1C,0x3C,0x0C,0x0C,0x0C,0x0C,0x0C,0x3F,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x33,0x03,0x06,0x0C,0x18,0x30,0x3F,0x00,0x00},
      {0x00,0x00,0x3F,0x03,0x06,0x0C,0x1E,0x03,0x03,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x06,0x06,0x0E,0x1E,0x16,0x36,0x3F,0x06,0x06,0x00,0x00},
      {0x00,0x00,0x3F,0x30,0x30,0x3E,0x3B,0x03,0x03,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x0E,0x18,0x30,0x30,0x3E,0x3B,0x33,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x3F,0x03,0x06,0x06,0x0C,0x0C,0x18,0x18,0x18,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x33,0x33,0x1E,0x33,0x33,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x33,0x37,0x1F,0x03,0x03,0x06,0x1C,0x00,0x00},
      {0x00,0x00,0x00,0x0C,0x1E,0x0C,0x00,0x00,0x0C,0x1E,0x0C,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x0C,0x1E,0x0C,0x00,0x00,0x0E,0x0C,0x18,0x00},
      {0x00,0x00,0x03,0x06,0x0C,0x18,0x30,0x18,0x0C,0x06,0x03,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x3F,0x00,0x00,0x3F,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x30,0x18,0x0C,0x06,0x03,0x06,0x0C,0x18,0x30,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x33,0x03,0x06,0x0C,0x0C,0x00,0x0C,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x33,0x37,0x3F,0x3F,0x3E,0x30,0x1F,0x00,0x00},
      {0x00,0x00,0x0C,0x1E,0x33,0x33,0x33,0x3F,0x33,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x3E,0x1B,0x1B,0x1B,0x1E,0x1B,0x1B,0x1B,0x3E,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x30,0x30,0x30,0x30,0x30,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x3E,0x1B,0x1B,0x1B,0x1B,0x1B,0x1B,0x1B,0x3E,0x00,0x00},
      {0x00,0x00,0x3F,0x30,0x30,0x30,0x3E,0x30,0x30,0x30,0x3F,0x00,0x00},
      {0x00,0x00,0x3F,0x30,0x30,0x30,0x3E,0x30,0x30,0x30,0x30,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x30,0x30,0x30,0x37,0x33,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x33,0x33,0x33,0x33,0x3F,0x33,0x33,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x1E,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x1E,0x00,0x00},
      {0x00,0x00,0x0F,0x03,0x03,0x03,0x03,0x03,0x03,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x33,0x33,0x36,0x3C,0x38,0x3C,0x36,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x30,0x30,0x30,0x30,0x30,0x30,0x30,0x30,0x3F,0x00,0x00},
      {0x00,0x00,0x33,0x33,0x3F,0x3F,0x3F,0x33,0x33,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x33,0x3B,0x3B,0x3F,0x3F,0x37,0x37,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x33,0x33,0x33,0x33,0x33,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x3E,0x33,0x33,0x33,0x3E,0x30,0x30,0x30,0x30,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x33,0x33,0x33,0x33,0x33,0x3F,0x1E,0x03,0x00},
      {0x00,0x00,0x3E,0x33,0x33,0x33,0x3E,0x3C,0x36,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x1E,0x33,0x30,0x30,0x1E,0x03,0x03,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x3F,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x00,0x00},
      {0x00,0x00,0x33,0x33,0x33,0x33,0x33,0x33,0x33,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x33,0x33,0x33,0x33,0x1E,0x1E,0x1E,0x0C,0x0C,0x00,0x00},
      {0x00,0x00,0x33,0x33,0x33,0x33,0x3F,0x3F,0x3F,0x3F,0x33,0x00,0x00},
      {0x00,0x00,0x33,0x33,0x1E,0x1E,0x0C,0x1E,0x1E,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x33,0x33,0x1E,0x1E,0x0C,0x0C,0x0C,0x0C,0x0C,0x00,0x00},
      {0x00,0x00,0x3F,0x03,0x06,0x06,0x0C,0x18,0x18,0x30,0x3F,0x00,0x00},
      {0x00,0x1E,0x18,0x18,0x18,0x18,0x18,0x18,0x18,0x18,0x18,0x1E,0x00},
      {0x00,0x00,0x30,0x30,0x18,0x18,0x0C,0x06,0x06,0x03,0x03,0x00,0x00},
      {0x00,0x1E,0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x1E,0x00},
      {0x00,0x00,0x0C,0x1E,0x33,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x3F,0x00},
      {0x00,0x18,0x0C,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x1E,0x03,0x1F,0x33,0x37,0x1B,0x00,0x00},
      {0x00,0x00,0x30,0x30,0x30,0x36,0x3B,0x33,0x33,0x3B,0x36,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x1E,0x33,0x30,0x30,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x03,0x03,0x03,0x1B,0x37,0x33,0x33,0x37,0x1B,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x1E,0x33,0x3F,0x30,0x30,0x1E,0x00,0x00},
      {0x00,0x00,0x0E,0x1B,0x18,0x18,0x3E,0x18,0x18,0x18,0x18,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x1F,0x36,0x36,0x1C,0x30,0x1E,0x33,0x1E},
      {0x00,0x00,0x30,0x30,0x30,0x36,0x3B,0x33,0x33,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x0C,0x0C,0x00,0x1C,0x0C,0x0C,0x0C,0x0C,0x1E,0x00,0x00},
      {0x00,0x00,0x06,0x06,0x00,0x0E,0x06,0x06,0x06,0x06,0x36,0x36,0x1C},
      {0x00,0x00,0x30,0x30,0x30,0x36,0x3C,0x38,0x3C,0x36,0x33,0x00,0x00},
      {0x00,0x00,0x1C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x1E,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x3E,0x3F,0x3F,0x3F,0x3F,0x33,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x36,0x3B,0x33,0x33,0x33,0x33,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x1E,0x33,0x33,0x33,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x36,0x3B,0x33,0x3B,0x36,0x30,0x30,0x30},
      {0x00,0x00,0x00,0x00,0x00,0x1B,0x37,0x33,0x37,0x1B,0x03,0x03,0x03},
      {0x00,0x00,0x00,0x00,0x00,0x36,0x3B,0x30,0x30,0x30,0x30,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x1E,0x33,0x1C,0x06,0x33,0x1E,0x00,0x00},
      {0x00,0x00,0x00,0x18,0x18,0x3E,0x18,0x18,0x18,0x1B,0x0E,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x33,0x33,0x33,0x33,0x37,0x1B,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x33,0x33,0x33,0x1E,0x1E,0x0C,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x33,0x33,0x3F,0x3F,0x3F,0x12,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x33,0x1E,0x0C,0x0C,0x1E,0x33,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x00,0x33,0x33,0x33,0x37,0x1B,0x03,0x33,0x1E},
      {0x00,0x00,0x00,0x00,0x00,0x3F,0x06,0x0C,0x18,0x30,0x3F,0x00,0x00},
      {0x00,0x0E,0x18,0x18,0x18,0x0C,0x38,0x0C,0x18,0x18,0x18,0x0E,0x00},
      {0x00,0x00,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x0C,0x00,0x00},
      {0x00,0x38,0x0C,0x0C,0x0C,0x18,0x0E,0x18,0x0C,0x0C,0x0C,0x38,0x00},
      {0x00,0x00,0x1A,0x3E,0x24,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x00,0x00,0x08,0x10,0x3F,0x10,0x08,0x00,0x00,0x00,0x00},
      {0x00,0x00,0x0C,0x1E,0x2D,0x0C,0x0C,0x0C,0x0C,0x0C,0x00,0x00,0x00},
    };

    /* 文字は一度だけテクスチャーに描き、色を変えて写す（白い字・透明な地） */
    static void *kb_tex;
    static void kb_font_tex(void) {
      if (kb_tex) return;
      static uint32_t px[97 * 6 * 13];
      for (int g = 0; g < 97; g++) for (int r = 0; r < 13; r++) for (int c = 0; c < 6; c++)
        px[r * 97 * 6 + g * 6 + c] = (kb_font[g][r] & (0x20 >> c)) ? 0xFFFFFFFFu : 0x00FFFFFFu;
      kb_tex = SDL_CreateTexture(nv_ren, 0x16362004, 0, 97 * 6, 13);   /* ARGB8888、静的 */
      SDL_UpdateTexture(kb_tex, 0, px, 97 * 6 * 4);
      SDL_SetTextureBlendMode(kb_tex, 1);                              /* SDL_BLENDMODE_BLEND */
    }
    /* 字の高さ h の文字列を (cx, cy) を中心に描く。文字 1 = ←、2 = ↑ */
    static void kb_text(const char *t, int cx, int cy, int h, uint8_t r, uint8_t g, uint8_t b) {
      kb_font_tex();
      int n = (int)strlen(t), w = h * 6 / 13; if (w < 1) w = 1;
      int x = cx - n * w / 2, y = cy - h / 2;
      SDL_SetTextureColorMod(kb_tex, r, g, b);
      for (; *t; t++, x += w) {
        int c = (unsigned char)*t, gi = c == 1 ? 95 : c == 2 ? 96 : (c >= 32 && c < 127 ? c - 32 : 0);
        int src[4] = { gi * 6, 0, 6, 13 }, dst[4] = { x, y, w, h };
        SDL_RenderCopy(nv_ren, kb_tex, src, dst);
      }
    }

    /* ---- 画面の Alto キーボード --------------------------------------------------------------
       並びと刻印と寸法は Alto II のキーボードの写真から（字のキー 1 個を 1 とし、1 段目の ESC の左端を 0）。
       段ごとに左端がずれ（2 段目 -0.5、3 段目 -0.25、4 段目 -0.75）、無刻印キー（上・中・下）は 2〜4 段目の右端。
       DEL は 1 段目、BS は 2 段目、LOCK は 4 段目の左端、5 段目は空白のバーだけ。全体の幅は -0.75〜16.5（KB_X0、KB_W）、5 段。
       キーに触れると押し、離すと離す（出来事 8: a = キーの番号、b = 1 押す / 0 離す。名前は nv_kb_name）。
       SHIFT と CTRL は、触れて離す間にほかのキーを押さなければ、次のキーを離すまで押したまま（もう一度触れると離す）。
       LOCK は触れるたびに入れる・切る */
    #define KB_X0 0.75f
    #define KB_W 17.25f
    typedef struct { const char *name, *top, *bot; float x, w; int row; } kb_key;
    static const kb_key kb_keys[] = {
      { "ESC", "", "ESC", 0, 1, 0 }, { "1", "!", "1", 1, 1, 0 }, { "2", "@", "2", 2, 1, 0 }, { "3", "#", "3", 3, 1, 0 },
      { "4", "$", "4", 4, 1, 0 }, { "5", "%", "5", 5, 1, 0 }, { "6", "~", "6", 6, 1, 0 }, { "7", "&", "7", 7, 1, 0 },
      { "8", "*", "8", 8, 1, 0 }, { "9", "(", "9", 9, 1, 0 }, { "0", ")", "0", 10, 1, 0 }, { "-", "`", "-", 11, 1, 0 },
      { "=", "+", "=", 12, 1, 0 }, { "\\\\", "|", "\\\\", 13, 1, 0 }, { "LF", "", "LF", 14, 1, 0 }, { "DEL", "", "DEL", 15, 1, 0 },
      { "TAB", "", "TAB", -0.5f, 2, 1 }, { "q", "", "Q", 1.5f, 1, 1 }, { "w", "", "W", 2.5f, 1, 1 }, { "e", "", "E", 3.5f, 1, 1 },
      { "r", "", "R", 4.5f, 1, 1 }, { "t", "", "T", 5.5f, 1, 1 }, { "y", "", "Y", 6.5f, 1, 1 }, { "u", "", "U", 7.5f, 1, 1 },
      { "i", "", "I", 8.5f, 1, 1 }, { "o", "", "O", 9.5f, 1, 1 }, { "p", "", "P", 10.5f, 1, 1 }, { "[", "{", "[", 11.5f, 1, 1 },
      { "]", "}", "]", 12.5f, 1, 1 }, { "ARROW", "\\x02", "\\x01", 13.5f, 1, 1 }, { "BS", "", "BS", 14.5f, 1, 1 },
      { "BTOP", "", "", 15.5f, 1, 1 },
      { "CTRL", "", "CTRL", -0.25f, 2, 2 }, { "a", "", "A", 1.75f, 1, 2 }, { "s", "", "S", 2.75f, 1, 2 }, { "d", "", "D", 3.75f, 1, 2 },
      { "f", "", "F", 4.75f, 1, 2 }, { "g", "", "G", 5.75f, 1, 2 }, { "h", "", "H", 6.75f, 1, 2 }, { "j", "", "J", 7.75f, 1, 2 },
      { "k", "", "K", 8.75f, 1, 2 }, { "l", "", "L", 9.75f, 1, 2 }, { ";", ":", ";", 10.75f, 1, 2 }, { "'", "\\\"", "'", 11.75f, 1, 2 },
      { "RET", "", "RETURN", 12.75f, 2, 2 },
      { "BMID", "", "", 14.75f, 1, 2 },
      { "LOCK", "", "LOCK", -0.75f, 1, 3 },
      { "LSHIFT", "", "SHIFT", 0.25f, 2, 3 }, { "z", "", "Z", 2.25f, 1, 3 }, { "x", "", "X", 3.25f, 1, 3 }, { "c", "", "C", 4.25f, 1, 3 },
      { "v", "", "V", 5.25f, 1, 3 }, { "b", "", "B", 6.25f, 1, 3 }, { "n", "", "N", 7.25f, 1, 3 }, { "m", "", "M", 8.25f, 1, 3 },
      { ",", "<", ",", 9.25f, 1, 3 }, { ".", ">", ".", 10.25f, 1, 3 }, { "/", "?", "/", 11.25f, 1, 3 },
      { "RSHIFT", "", "SHIFT", 12.25f, 2, 3 },
      { "BBOT", "", "", 14.25f, 1, 3 },
      { " ", "", "", 2.75f, 9, 4 },
    };
    #define KB_N ((int)(sizeof kb_keys / sizeof kb_keys[0]))
    static int kb_down[KB_N];                /* 押している指の数（と、掛けたままの SHIFT・CTRL は 1） */
    static int kb_latch[KB_N];               /* 掛けたままの SHIFT・CTRL */
    static int kb_skip[KB_N];                /* 掛けたままを解いた指：離しても何もしない */
    static int kb_used[KB_N];                /* 修飾キーを押している間に、ほかのキーが押された */
    static int kb_lock;
    static int kb_fid_on[10], kb_fidk[10]; static int64_t kb_fid[10];
    static int kb_mod(int k) { const char *n = kb_keys[k].name; return !strcmp(n, "LSHIFT") || !strcmp(n, "RSHIFT") || !strcmp(n, "CTRL"); }
    static void kb_rect(int k, int *r) {
      float u = vw / KB_W, rh = kb_h / 5.0f; int y0 = vh - bar_h - kb_h, pad = (int)(u * 0.06f) + 1;
      r[0] = (int)((kb_keys[k].x + KB_X0) * u) + pad; r[1] = y0 + (int)(kb_keys[k].row * rh) + pad;
      r[2] = (int)(kb_keys[k].w * u) - 2 * pad; r[3] = (int)rh - 2 * pad;
    }
    static void kb_send(int k, int down) { tp_push(8, k, down); view_changed = 1; }
    static void kb_press(int k) {
      if (!strcmp(kb_keys[k].name, "LOCK")) { kb_lock = !kb_lock; kb_send(k, kb_lock); return; }
      if (kb_mod(k) && kb_latch[k]) {         /* 掛けたままの SHIFT・CTRL にもう一度触れた：離すだけ（字は打たない） */
        kb_latch[k] = 0; kb_skip[k] = 1; view_changed = 1;
        if (kb_down[k] > 0 && --kb_down[k] == 0) kb_send(k, 0);
        return;
      }
      if (kb_down[k]++ == 0) kb_send(k, 1);
      if (kb_mod(k)) kb_used[k] = 0;
      else for (int i = 0; i < KB_N; i++) if (kb_mod(i) && kb_down[i]) kb_used[i] = 1;
    }
    static void kb_release(int k) {
      if (!strcmp(kb_keys[k].name, "LOCK")) return;
      if (kb_skip[k]) { kb_skip[k] = 0; return; }
      if (kb_mod(k) && !kb_used[k] && !kb_latch[k]) { kb_latch[k] = 1; view_changed = 1; return; }   /* 掛けたままにする */
      if (kb_down[k] > 0 && --kb_down[k] == 0) kb_send(k, 0);
      if (!kb_mod(k))                         /* 字のキーを離したら、掛けたままの修飾キーを離す */
        for (int i = 0; i < KB_N; i++) if (kb_latch[i]) { kb_latch[i] = 0; if (kb_down[i] > 0 && --kb_down[i] == 0) kb_send(i, 0); }
    }
    static int kb_hit(float x, float y) {
      if (!kb_on || y < vh - bar_h - kb_h || y >= vh - bar_h) return 0;
      for (int k = 0; k < KB_N; k++) { int r[4]; kb_rect(k, r); if (x >= r[0] - 3 && x < r[0] + r[2] + 3 && y >= r[1] - 3 && y < r[1] + r[3] + 3) return k + 1; }
      return -1;
    }
    static int kb_finger(uint32_t type, int64_t id, float x, float y) {
      if (type == 0x700) {
        int k = kb_hit(x, y);
        if (k == 0) return 0;
        for (int i = 0; i < 10; i++) if (!kb_fid_on[i]) {
          kb_fid_on[i] = 1; kb_fid[i] = id; kb_fidk[i] = k - 1;
          if (k > 0) kb_press(k - 1);
          break;
        }
        return 1;
      }
      for (int i = 0; i < 10; i++) if (kb_fid_on[i] && kb_fid[i] == id) {
        if (type == 0x701) { if (kb_fidk[i] >= 0) kb_release(kb_fidk[i]); kb_fid_on[i] = 0; }
        return 1;
      }
      return 0;
    }
    /* ---- キーの字を、スマホに入っている Roboto（/system/fonts）で描く ---------------------------------
       stb_truetype（public domain、android/native/stb_truetype.h）で輪郭から描く。フォントが読めなければ、上の 6x13 のドットの字。
       キーごとに、その大きさの字の絵（アルファだけ）を一度作ってテクスチャーに取っておく（キーの大きさが変われば作り直す）。
       字の大きさはキーの高さに対する大文字の高さ：一字 50%、二段の字 30%（字の形の上下の中心を 29% と 71% に置く）、名前 34%（幅に収まるまで縮める）。
       Roboto に無い ← と ↑ は線で描く */
    #define STB_TRUETYPE_IMPLEMENTATION
    #define STBTT_STATIC
    #include "stb_truetype.h"
    static stbtt_fontinfo kb_tt; static int kb_tt_ok = -1; static float kb_tt_cap; static unsigned char *kb_tt_buf;
    static void *kb_lab[KB_N]; static int kb_lab_w[KB_N], kb_lab_h[KB_N];
    static int kb_tt_load(void) {
      if (kb_tt_ok >= 0) return kb_tt_ok;
      static const char *paths[] = { "/system/fonts/Roboto-Regular.ttf", "/system/fonts/DroidSans.ttf", 0 };
      kb_tt_ok = 0;
      for (int i = 0; paths[i] && !kb_tt_ok; i++) {
        FILE *f = fopen(paths[i], "rb"); if (!f) continue;
        fseek(f, 0, SEEK_END); long n = ftell(f); rewind(f);
        unsigned char *b = (unsigned char *)malloc(n);
        if (b && fread(b, 1, n, f) == (size_t)n && stbtt_InitFont(&kb_tt, b, stbtt_GetFontOffsetForIndex(b, 0))) {
          int x0, y0, x1, y1;
          if (stbtt_GetCodepointBox(&kb_tt, 'H', &x0, &y0, &x1, &y1) && y1 > 0) { kb_tt_cap = (float)y1; kb_tt_buf = b; kb_tt_ok = 1; }
        }
        if (!kb_tt_ok) free(b);
        fclose(f);
      }
      return kb_tt_ok;
    }
    static unsigned char *kb_al; static int kb_alw, kb_alh;    /* 作り中の字の絵（アルファ） */
    static void kb_al_dot(int x, int y, int a) { if (x >= 0 && x < kb_alw && y >= 0 && y < kb_alh && a > kb_al[y * kb_alw + x]) kb_al[y * kb_alw + x] = a; }
    static void kb_al_line(float x0, float y0, float x1, float y1, float th) {
      int n = (int)(fabsf(x1 - x0) + fabsf(y1 - y0)) + 1, t = (int)(th + 0.5f); if (t < 1) t = 1;
      for (int i = 0; i <= n; i++) { float x = x0 + (x1 - x0) * i / n, y = y0 + (y1 - y0) * i / n;
        for (int dy = 0; dy < t; dy++) for (int dx = 0; dx < t; dx++) kb_al_dot((int)(x - th / 2) + dx, (int)(y - th / 2) + dy, 255); }
    }
    static float kb_tt_width(const char *t, float sc) {
      float w = 0; for (; *t; t++) { int adv, lsb; stbtt_GetCodepointHMetrics(&kb_tt, (unsigned char)*t, &adv, &lsb); w += adv * sc; } return w;
    }
    /* t を大文字の高さ h で、(cx, cy) を中心に描く。ink なら字の形の上下の中心を cy に合わせる */
    static void kb_tt_text(const char *t, float cx, float cy, float h, int ink) {
      if (t[0] == 1 || t[0] == 2) {          /* ← ↑ */
        float th = h * 0.13f; if (th < 2) th = 2;
        if (t[0] == 2) { kb_al_line(cx, cy - h / 2, cx, cy + h / 2, th); kb_al_line(cx, cy - h / 2, cx - h * 0.35f, cy - h * 0.1f, th); kb_al_line(cx, cy - h / 2, cx + h * 0.35f, cy - h * 0.1f, th); }
        else { kb_al_line(cx - h / 2, cy, cx + h / 2, cy, th); kb_al_line(cx - h / 2, cy, cx - h * 0.1f, cy - h * 0.35f, th); kb_al_line(cx - h / 2, cy, cx - h * 0.1f, cy + h * 0.35f, th); }
        return;
      }
      float sc = h / kb_tt_cap, x = cx - kb_tt_width(t, sc) / 2; int base = (int)(cy + h / 2);
      if (ink) {
        int top = 1 << 30, bot = -(1 << 30);
        for (const char *q = t; *q; q++) { int a, b, c, d; stbtt_GetCodepointBitmapBox(&kb_tt, (unsigned char)*q, sc, sc, &a, &b, &c, &d); if (c > a) { if (b < top) top = b; if (d > bot) bot = d; } }
        if (bot > top) base = (int)cy - (top + bot) / 2;
      }
      for (; *t; t++) {
        int c = (unsigned char)*t, w, hh, xo, yo, adv, lsb;
        unsigned char *g = stbtt_GetCodepointBitmap(&kb_tt, sc, sc, c, &w, &hh, &xo, &yo);
        if (g) { for (int j = 0; j < hh; j++) for (int i = 0; i < w; i++) kb_al_dot((int)x + xo + i, base + yo + j, g[j * w + i]); stbtt_FreeBitmap(g, 0); }
        stbtt_GetCodepointHMetrics(&kb_tt, c, &adv, &lsb); x += adv * sc;
      }
    }
    /* キー k の字の絵を、大きさ w×h で作る（作れなければ 0） */
    static void *kb_tt_label(int k, int w, int h) {
      if (kb_lab[k] && kb_lab_w[k] == w && kb_lab_h[k] == h) return kb_lab[k];
      if (kb_lab[k]) { SDL_DestroyTexture(kb_lab[k]); kb_lab[k] = 0; }
      const kb_key *K = &kb_keys[k];
      if (!K->bot[0] || w < 4 || h < 4) return 0;
      kb_alw = w; kb_alh = h; kb_al = (unsigned char *)calloc(w * h, 1); if (!kb_al) return 0;
      int two = K->top[0] != 0, n = (int)strlen(K->bot);
      float ch = h * (two ? 0.30f : n <= 1 ? 0.50f : 0.34f);
      if (n > 1) { float tw = kb_tt_width(K->bot, ch / kb_tt_cap); if (tw > w - 8) ch *= (w - 8) / tw; }
      if (two) { kb_tt_text(K->top, w / 2.0f, h * 0.29f, ch, 1); kb_tt_text(K->bot, w / 2.0f, h * 0.71f, ch, 1); }
      else kb_tt_text(K->bot, w / 2.0f, h / 2.0f, ch, 0);
      uint32_t *px = (uint32_t *)malloc(w * h * 4);
      if (px) for (int i = 0; i < w * h; i++) px[i] = ((uint32_t)kb_al[i] << 24) | 0x141414u;
      void *tex = px ? SDL_CreateTexture(nv_ren, 0x16362004, 0, w, h) : 0;   /* ARGB8888、静的 */
      if (tex) { SDL_UpdateTexture(tex, 0, px, w * 4); SDL_SetTextureBlendMode(tex, 1); }
      free(px); free(kb_al); kb_al = 0;
      kb_lab[k] = tex; kb_lab_w[k] = w; kb_lab_h[k] = h;
      return tex;
    }
    /* 名前一つ（帯のボタン）の字の絵：大文字の高さは h の capf 倍（幅 w に収まるまで縮める）、色は rgb */
    static void *tt_name_tex(const char *t, int w, int h, float capf, uint32_t rgb) {
      if (!t[0] || w < 4 || h < 4) return 0;
      kb_alw = w; kb_alh = h; kb_al = (unsigned char *)calloc(w * h, 1); if (!kb_al) return 0;
      float ch = h * capf, tw = kb_tt_width(t, ch / kb_tt_cap);
      if (tw > w - 10) ch *= (w - 10) / tw;
      kb_tt_text(t, w / 2.0f, h / 2.0f, ch, 0);
      uint32_t *px = (uint32_t *)malloc(w * h * 4);
      if (px) for (int i = 0; i < w * h; i++) px[i] = ((uint32_t)kb_al[i] << 24) | (rgb & 0xFFFFFFu);
      void *tex = px ? SDL_CreateTexture(nv_ren, 0x16362004, 0, w, h) : 0;
      if (tex) { SDL_UpdateTexture(tex, 0, px, w * 4); SDL_SetTextureBlendMode(tex, 1); }
      free(px); free(kb_al); kb_al = 0;
      return tex;
    }
    static void kb_draw(void) {
      if (!kb_on) return;
      int q[4] = { 0, vh - bar_h - kb_h, vw, kb_h }, r[4];
      SDL_SetRenderDrawColor(nv_ren, 24, 24, 24, 255); SDL_RenderFillRect(nv_ren, q);
      for (int k = 0; k < KB_N; k++) {
        kb_rect(k, r);
        int on = kb_down[k] > 0 || (!strcmp(kb_keys[k].name, "LOCK") && kb_lock);
        int blank = kb_keys[k].bot[0] == 0 && kb_keys[k].name[0] != ' ';
        uint8_t c = on ? 200 : 225;
        if (blank && !on) SDL_SetRenderDrawColor(nv_ren, 196, 116, 60, 255);   /* 無刻印キーはくすんだオレンジ（黒い背景に沈まないように） */
        else SDL_SetRenderDrawColor(nv_ren, c, c, on ? 140 : c, 255);
        SDL_RenderFillRect(nv_ren, r);
        if (kb_tt_load()) { void *t = kb_tt_label(k, r[2], r[3]); if (t) SDL_RenderCopy(nv_ren, t, 0, r); continue; }
        /* （Roboto が無いとき）ドットの字の高さ：二段の字は各段がキーの高さの 48%、一字だけは 72%、二字以上の名前は 56%（キーの幅に収まるまで縮める）。
           倍率は切りのよい数にそろえない（ドットの不揃いより、字の大きさを取る） */
        int two = kb_keys[k].top[0] != 0, n = (int)strlen(kb_keys[k].bot);
        int h = r[3] * (two ? 48 : n <= 1 ? 72 : 56) / 100;
        if (n > 1 && n * h * 6 / 13 > r[2] - 6) h = (r[2] - 6) * 13 / (6 * n);
        if (h < 7) h = 7;
        if (two) {
          kb_text(kb_keys[k].top, r[0] + r[2] / 2, r[1] + r[3] * 27 / 100, h, 20, 20, 20);
          kb_text(kb_keys[k].bot, r[0] + r[2] / 2, r[1] + r[3] * 73 / 100, h, 20, 20, 20);
        } else kb_text(kb_keys[k].bot, r[0] + r[2] / 2, r[1] + r[3] / 2, h, 20, 20, 20);
      }
      SDL_SetRenderDrawColor(nv_ren, 0, 0, 0, 255);
    }

    /* ---- 下の帯: 赤・黄・青のボタンと、右の 2 列 3 段の小さなボタン -------------------------------
       色のボタンは触れている間そのボタンを押す（別の指でカーソルを動かせば、ドラッグや同時押しになる）。
       PASTE  クリップボードの文字を打ち込む（出来事 7, a=1。Alt+V と同じ）
       COPY   SMALLTALK-72 の写し取りの始め・終わり（7, a=2。Alt+C・Alt+X と同じ。写し取り中は光る）
       FIT    表示を画面に合う大きさに戻す
       SAVE   この時点の状態を alto.state に保存する（7, a=3。F12 と同じ）
       SPEED  実機の速さ・全速を切り替える（7, a=4。F11 と同じ。全速のときは光る）
       KEYS   画面の Alto キーボードを出す・しまう（出している間は光る） */
    enum { B_RED = 1, B_YELLOW, B_BLUE, B_PASTE, B_COPY, B_FIT, B_SAVE, B_SPEED, B_KEYS, B_N };
    static const char *bar_names[B_N] = { "", "", "", "", "PASTE", "COPY", "FIT", "SAVE", "SPEED", "KEYS" };
    static int nv_full_on;                   /* 全速か（nv_fullspeed） */
    static int bar_fid_on[8], bar_which[8]; static int64_t bar_fid[8];
    static int bar_lit[B_N];                 /* 押されて光っている */
    static void bar_rect(int b, int *r) {     /* ボタン b の四角（x, y, w, h） */
      int y0 = vh - bar_h, pad = bar_h / 14, cw = (int)(vw * 0.6f), sw = (vw - cw) / 2;
      if (b <= B_BLUE) { int w = cw / 3; r[0] = (b - 1) * w + pad; r[1] = y0 + pad; r[2] = w - 2 * pad; r[3] = bar_h - 2 * pad; }
      else { int i = b - B_PASTE, h = bar_h / 3; r[0] = cw + (i / 3) * sw + pad / 2; r[1] = y0 + (i % 3) * h + pad / 2; r[2] = sw - pad; r[3] = h - pad; }
    }
    static int bar_hit(float x, float y) {
      if (y < vh - bar_h) return 0;
      for (int b = 1; b < B_N; b++) { int r[4]; bar_rect(b, r); if (x >= r[0] - 4 && x < r[0] + r[2] + 4 && y >= r[1] - 4 && y < r[1] + r[3] + 4) return b; }
      return -1;                             /* 帯の上だが、どのボタンでもない */
    }
    static void bar_down(int b, uint32_t now) {
      (void)now;
      if (b <= B_BLUE) { hold(b, 1); return; }
      bar_lit[b] = 1; view_changed = 1;
      if (b == B_PASTE) tp_push(7, 1, 0);
      if (b == B_COPY) tp_push(7, 2, 0);
      if (b == B_SAVE) tp_push(7, 3, 0);
      if (b == B_SPEED) tp_push(7, 4, 0);
      if (b == B_FIT) { vs = vfit; view_clamp(); }
      if (b == B_KEYS) { kb_on = !kb_on; vfit = 0; view_clamp(); }
    }
    static void bar_up(int b) {
      if (b <= B_BLUE) hold(b, 0);
      else { bar_lit[b] = 0; view_changed = 1; }
    }
    /* 帯の上の指なら扱って 1 を返す */
    static int bar_finger(uint32_t type, int64_t id, float x, float y, uint32_t now) {
      if (type == 0x700) {
        int b = bar_hit(x, y);
        if (b == 0) return 0;
        for (int i = 0; i < 8; i++) if (!bar_fid_on[i]) {
          bar_fid_on[i] = 1; bar_fid[i] = id; bar_which[i] = b;
          if (b > 0) bar_down(b, now);
          break;
        }
        return 1;
      }
      for (int i = 0; i < 8; i++) if (bar_fid_on[i] && bar_fid[i] == id) {
        if (type == 0x701) { if (bar_which[i] > 0) bar_up(bar_which[i]); bar_fid_on[i] = 0; }
        return 1;
      }
      return 0;
    }
    static void bar_draw(void) {
      static const uint8_t col[4][3] = { { 0, 0, 0 }, { 200, 60, 50 }, { 220, 180, 40 }, { 50, 100, 210 } };
      int r[4], q[4] = { 0, vh - bar_h, vw, bar_h };
      SDL_SetRenderDrawColor(nv_ren, 32, 32, 32, 255); SDL_RenderFillRect(nv_ren, q);
      for (int b = 1; b < B_N; b++) {
        bar_rect(b, r);
        int on = b <= B_BLUE ? btn_hold[b] > 0
               : bar_lit[b] || (b == B_COPY && nv_cap_on) || (b == B_SPEED && nv_full_on) || (b == B_KEYS && kb_on);
        if (b <= B_BLUE) {
          float k = on ? 1.0f : 0.45f;
          SDL_SetRenderDrawColor(nv_ren, (uint8_t)(col[b][0] * k), (uint8_t)(col[b][1] * k), (uint8_t)(col[b][2] * k), 255);
        } else SDL_SetRenderDrawColor(nv_ren, on ? 150 : 80, on ? 150 : 80, on ? 150 : 80, 255);
        SDL_RenderFillRect(nv_ren, r);
        if (on) {                            /* 押している間は白い縁 */
          int t = bar_h / 40 + 2, e[4][4] = { { r[0], r[1], r[2], t }, { r[0], r[1] + r[3] - t, r[2], t }, { r[0], r[1], t, r[3] }, { r[0] + r[2] - t, r[1], t, r[3] } };
          SDL_SetRenderDrawColor(nv_ren, 255, 255, 255, 255);
          for (int i = 0; i < 4; i++) SDL_RenderFillRect(nv_ren, e[i]);
        }
        if (b > B_BLUE && kb_tt_load()) {        /* Roboto の白い字（キーの字と同じ。ボタンの大きさが変われば作り直す） */
          static void *lab[B_N]; static int lw_[B_N], lh_[B_N];
          if (!lab[b] || lw_[b] != r[2] || lh_[b] != r[3]) {
            if (lab[b]) SDL_DestroyTexture(lab[b]);
            lab[b] = tt_name_tex(bar_names[b], r[2], r[3], 0.40f, 0xFFFFFFu); lw_[b] = r[2]; lh_[b] = r[3];
          }
          if (lab[b]) { SDL_RenderCopy(nv_ren, lab[b], 0, r); continue; }
        }
        if (b > B_BLUE) {
          int h = r[3] * 6 / 10, lw = (int)strlen(bar_names[b]) * h * 6 / 13;
          if (lw > r[2] - 8) h = h * (r[2] - 8) / lw;
          kb_text(bar_names[b], r[0] + r[2] / 2, r[1] + r[3] / 2, h, 255, 255, 255);
        }
      }
      SDL_SetRenderDrawColor(nv_ren, 0, 0, 0, 255);
    }


    /* ---- 右上のメニューのボタン（三本線）。触れて離すと AltoActivity.showMenu（Android 標準のダイアログ） ---- */
    static int64_t mn_fid; static int mn_on;
    static void mn_rect(int *r) { int s = bar_h * 3 / 10; if (s < 48) s = 48; r[2] = r[3] = s; r[0] = vw - s - s / 4; r[1] = s / 4; }
    static int mn_finger(uint32_t type, int64_t id, float x, float y) {
      int r[4]; mn_rect(r);
      int in = x >= r[0] - 8 && x < r[0] + r[2] + 8 && y >= r[1] - 8 && y < r[1] + r[3] + 8;
      if (type == 0x700) { if (!in) return 0; mn_on = 1; mn_fid = id; view_changed = 1; return 1; }
      if (!mn_on || id != mn_fid) return 0;
      if (type == 0x701) { mn_on = 0; view_changed = 1; if (in) nv_java("showMenu", "()V"); }
      return 1;
    }
    static void mn_draw(void) {
      int r[4]; mn_rect(r);
      SDL_SetRenderDrawBlendMode(nv_ren, 1);
      SDL_SetRenderDrawColor(nv_ren, 40, 40, 40, mn_on ? 230 : 150); SDL_RenderFillRect(nv_ren, r);
      SDL_SetRenderDrawColor(nv_ren, 255, 255, 255, 255);
      int t = r[3] / 10 + 1;
      for (int i = 0; i < 3; i++) { int q[4] = { r[0] + r[2] / 5, r[1] + r[3] * (i + 1) / 4 - t / 2, r[2] * 3 / 5, t }; SDL_RenderFillRect(nv_ren, q); }
      SDL_SetRenderDrawBlendMode(nv_ren, 0);
      SDL_SetRenderDrawColor(nv_ren, 0, 0, 0, 255);
    }

    static int tp_mode;                /* 0 なし 1 一本指 2 二本指 3 二本指の後、指が全部離れるのを待つ */
    static int tp_n;                   /* いま触れている指の数 */
    static int64_t f_id, g_id;         /* 一本目・二本目の指 */
    static float f_x0, f_y0, f_x, f_y, g_x, g_y;
    static uint32_t f_t0, tp_up_t, two_t0, two_last;
    static int f_moved, f_btn, f_k, tp_taps;
    static int g_on;                   /* ドラッグ中に置いた二本目の指（一本目を離すと、こちらでドラッグを続ける） */
    static float pin_d0, pin_s0, pin_ax, pin_ay, two_move;

    static void tp_tick(uint32_t now) {
      for (int c = 1; c <= 3; c++) if (tp_rel_at[c] && (int32_t)(now - tp_rel_at[c]) >= 0) tp_release(c);
      if (tp_mode == 0 && tp_taps && now - tp_up_t >= TP_GAP) { tp_click(tp_taps, now); tp_taps = 0; }
      if (tp_mode == 1 && !f_moved && !f_btn && now - f_t0 >= TP_HOLD) { f_btn = f_k + 1; tp_press(f_btn); }
    }
    static void pin_start(void) {
      float dx = g_x - f_x, dy = g_y - f_y;
      pin_d0 = dx * dx + dy * dy; pin_d0 = pin_d0 > 1 ? __builtin_sqrtf(pin_d0) : 1;
      pin_s0 = vs;
      pin_ax = ((f_x + g_x) / 2 - vx) / vs; pin_ay = ((f_y + g_y) / 2 - vy) / vs;
    }
    static void tp_finger(uint32_t type, int64_t id, float nx, float ny, uint32_t now) {
      float x = nx * vw, y = ny * vh, thr = (vw < vh ? vw : vh) * 0.02f;
      if (type == 0x700) {                                   /* 指が触れた */
        tp_n++;
        if (tp_mode == 0 && tp_n == 1) {
          f_k = (tp_taps && now - tp_up_t < TP_GAP) ? tp_taps : 0;
          tp_taps = 0;
          tp_mode = 1; f_id = id; f_x0 = f_x = x; f_y0 = f_y = y; f_t0 = now; f_moved = 0; f_btn = 0;
        } else if (tp_mode == 1 && tp_n == 2 && f_btn) {      /* ボタンを押したままのドラッグ中: 持ち替えの指 */
          g_on = 1; g_id = id; g_x = x; g_y = y;
        } else if (tp_mode == 1 && tp_n == 2) {
          if (f_btn) tp_release(f_btn);
          tp_taps = 0; f_btn = 0;
          tp_mode = 2; g_id = id; g_x = x; g_y = y; two_t0 = now; two_move = 0;
          pin_start();
        }
      } else if (type == 0x702) {                            /* 指が動いた */
        if (tp_mode == 1 && g_on && id == g_id) {             /* 持ち替えの指も、動いた分だけカーソルを動かす */
          float dx = x - g_x, dy = y - g_y;
          g_x = x; g_y = y;
          tp_move(dx, dy);
        } else if (tp_mode == 1 && id == f_id) {
          float dx = x - f_x, dy = y - f_y;
          f_x = x; f_y = y;
          if (!f_moved) {
            float ex = x - f_x0, ey = y - f_y0;
            if (ex * ex + ey * ey < thr * thr && !f_btn) return;
            f_moved = 1;
            if (!f_btn && f_k) { f_btn = f_k + 1; tp_press(f_btn); }
            dx = ex; dy = ey;                                /* 動き出しまでの分もまとめて */
          }
          tp_move(dx, dy);
        } else if (tp_mode == 2 && (id == f_id || id == g_id)) {
          float ox = (f_x + g_x) / 2, oy = (f_y + g_y) / 2;
          if (id == f_id) { f_x = x; f_y = y; } else { g_x = x; g_y = y; }
          float mx = (f_x + g_x) / 2, my = (f_y + g_y) / 2;
          two_move += (mx - ox) * (mx - ox) + (my - oy) * (my - oy) > 0 ? __builtin_sqrtf((mx - ox) * (mx - ox) + (my - oy) * (my - oy)) : 0;
          float dx = g_x - f_x, dy = g_y - f_y, d = __builtin_sqrtf(dx * dx + dy * dy);
          if (d < 1) d = 1;
          float ns = pin_s0 * d / pin_d0;
          if (ns > pin_s0 * 1.02f || ns < pin_s0 * 0.98f) two_move += thr;   /* 指の間が変われば、タップではない */
          vs = ns; if (vs < vfit) vs = vfit;
          vx = mx - pin_ax * vs; vy = my - pin_ay * vs;
          view_clamp(); view_changed = 1;
        }
      } else if (type == 0x701) {                            /* 指が離れた */
        if (tp_n > 0) tp_n--;
        if (tp_mode == 1 && g_on && id == f_id && f_btn) {   /* 一本目を離した: 二本目でドラッグを続ける */
          f_id = g_id; f_x = g_x; f_y = g_y; f_moved = 1; g_on = 0;
        } else if (tp_mode == 1 && g_on && id == g_id) {
          g_on = 0;
        } else if (tp_mode == 1 && id == f_id) {
          if (f_btn) tp_release(f_btn);
          else if (!f_moved) {
            tp_taps = f_k + 1; tp_up_t = now;
            if (tp_taps >= 3) { tp_click(3, now); tp_taps = 0; }
          }
          tp_mode = 0;
        } else if (tp_mode == 2 || tp_mode == 3) {
          if (tp_n == 0) {
            if (two_move < thr && now - two_t0 < 400) {          /* 二本指のタップ。続けて 2 回なら表示を戻す */
              if (two_last && now - two_last < 500) { vs = vfit; view_clamp(); view_changed = 1; two_last = 0; }
              else two_last = now;
            }
            tp_mode = 0;
          } else tp_mode = 3;                                 /* 一本離れた: 残りの指は全部離れるまで使わない */
        }
        if (tp_n == 0 && tp_mode != 0) { if (tp_mode == 1 && f_btn) tp_release(f_btn); tp_mode = 0; }
        if (tp_n == 0) g_on = 0;
      }
    }
    #endif

    /* 前に出した画面と同じなら出さない（止まった画面で CPU を使わない）。窓のイベントの後は必ず出す */
    static uint32_t nv_last[NV_W * NV_H];
    static int nv_force = 1;
    static int64_t nv_shown = 0;
    int64_t nv_presented(void) { return nv_shown; }
    void nv_present(void) {
    #ifdef __ANDROID__
      /* Android では、1 回出しただけだと前の絵のまま見えることがあるので、変わった後もしばらく（30 回）出し直す */
      static int again;
      view_clamp();
      if (view_changed) { nv_force = 1; view_changed = 0; }
      if (!nv_force && memcmp(nv_px, nv_last, sizeof nv_px) == 0) { if (again == 0) return; again--; }
      else again = 30;
    #else
      if (!nv_force && memcmp(nv_px, nv_last, sizeof nv_px) == 0) return;
    #endif
      memcpy(nv_last, nv_px, sizeof nv_px);
      nv_force = 0; nv_shown++;
      SDL_UpdateTexture(nv_tex, 0, nv_px, NV_W * 4);
      SDL_RenderClear(nv_ren);
    #ifdef __ANDROID__
      int dst[4] = { (int)(vx + 0.5f), (int)(vy + 0.5f), (int)(NV_W * vs + 0.5f), (int)(NV_H * vs + 0.5f) };
      SDL_RenderCopy(nv_ren, nv_tex, 0, dst);
      kb_draw();
      bar_draw();
      mn_draw();
    #else
      SDL_RenderCopy(nv_ren, nv_tex, 0, 0);
    #endif
      SDL_RenderPresent(nv_ren);
    }

    int64_t nv_poll(void) {
      unsigned char ev[64];
    #ifdef __ANDROID__
      if (vw == 0) { view_clamp(); tp_push(4, (int64_t)px, (int64_t)py); }   /* 始めにカーソルを画面の真ん中へ */
      { static int n; if (++n % 10 == 0 && nv_java("takeRequest", "()I") == 1) return 11; }   /* メニューの Quit・起動し直し */
      tp_tick(SDL_GetTicks());
      for (;;) {
        if (tp_qh != tp_qt) {
          tp_ev e = tp_q[tp_qh]; tp_qh = (tp_qh + 1) % 64;
          nv_a = e.a; nv_b = e.b; return e.k;
        }
        if (SDL_PollEvent(ev) != 1) return 0;
        uint32_t type; memcpy(&type, ev, 4);
        if (type >= 0x700 && type <= 0x702) {
          int64_t fid; float fx, fy; memcpy(&fid, ev + 16, 8); memcpy(&fx, ev + 24, 4); memcpy(&fy, ev + 28, 4);
          uint32_t now = SDL_GetTicks();
          if (!mn_finger(type, fid, fx * vw, fy * vh) && !kb_finger(type, fid, fx * vw, fy * vh) &&
              !bar_finger(type, fid, fx * vw, fy * vh, now)) tp_finger(type, fid, fx, fy, now);
          continue;
        }
        if (type == 0x300) {                                  /* 戻るボタン（SDL_SCANCODE_AC_BACK）: 終えるか尋ねる */
          int32_t sc; memcpy(&sc, ev + 16, 4);
          if (sc == 270) { if (ev[13] == 0) return 9; continue; }
        }
        if (type == 0x301) { int32_t sc; memcpy(&sc, ev + 16, 4); if (sc == 270) continue; }
        if (type == 0x103) return 10;                         /* SDL_APP_WILLENTERBACKGROUND: ディスクを書き戻す */
        if (type == 0x400) {                                  /* つないだマウス: 画面の点を Alto の点に */
          int32_t x, y; memcpy(&x, ev + 20, 4); memcpy(&y, ev + 24, 4);
          px = (x - vx) / vs; py = (y - vy) / vs;
          if (px < 0) px = 0; if (px > NV_W - 1) px = NV_W - 1;
          if (py < 0) py = 0; if (py > NV_H - 1) py = NV_H - 1;
          nv_a = (int64_t)px; nv_b = (int64_t)py;
          return 4;
        }
    #else
      while (SDL_PollEvent(ev) == 1) {
        uint32_t type; memcpy(&type, ev, 4);
    #endif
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

    void nv_set_clipboard(const char *t) { SDL_SetClipboardText(t); }
    /* 写し取り中か（Android の帯の COPY を光らせる） */
    void nv_capturing(int64_t on) {
      if (nv_cap_on != (int)on) { nv_cap_on = (int)on; nv_force = 1; }
    #ifdef __ANDROID__
      view_changed = 1;
    #endif
    }
    /* 画面のキーボードのキー k の Alto の名前（出来事 8） */
    const char *nv_kb_name(int64_t k) {
    #ifdef __ANDROID__
      return k >= 0 && k < KB_N ? kb_keys[k].name : "";
    #else
      (void)k; return "";
    #endif
    }
    /* 全速か（Android の帯の SPEED を光らせる） */
    void nv_fullspeed(int64_t on) {
    #ifdef __ANDROID__
      if (nv_full_on != (int)on) { nv_full_on = (int)on; view_changed = 1; }
    #else
      (void)on;
    #endif
    }
    /* 知らせるだけの小さな窓（Android ではタイトルが見えないので） */
    void nv_note(const char *msg) {
    #ifdef __ANDROID__
      SDL_ShowSimpleMessageBox(0x40, "altorb", msg, nv_win);
    #else
      (void)msg;
    #endif
    }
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
    static char nv_clock_buf[32];
    const char *nv_clock(void) {               /* --clock-year: "月 日 時 分 秒"（その地の時刻） */
      time_t t = time(0); struct tm *m = localtime(&t);
      strftime(nv_clock_buf, sizeof nv_clock_buf, "%m %d %H %M %S", m);
      return nv_clock_buf;
    }
    static char nv_stamp_buf[32];
    const char *nv_stamp(void) {               /* 保存の名前に付ける日時 */
      time_t t = time(0); struct tm *m = localtime(&t);
      strftime(nv_stamp_buf, sizeof nv_stamp_buf, "%Y%m%d-%H%M%S", m);
      return nv_stamp_buf;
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
  ffi_func :nv_set_clipboard, [:str], :void
  ffi_func :nv_capturing, [:long], :void
  ffi_func :nv_note, [:str], :void
  ffi_func :nv_kb_name, [:long], :str
  ffi_func :nv_stamp, [], :str
  ffi_func :nv_fullspeed, [:long], :void
  ffi_func :nv_title, [:str], :void
  ffi_func :nv_delay, [:long], :void
  ffi_func :nv_date, [], :str
  ffi_func :nv_clock, [], :str
  ffi_func :nv_ppm, [:str], :void
  ffi_func :nv_push_key, [:long, :long], :void
  ffi_func :nv_ask, [:str, :str, :str, :long], :long
  ffi_func :nv_close, [], :void
end
