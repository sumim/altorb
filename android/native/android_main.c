/* Android の入口: SDL の Java 側（AltoActivity）が SDL_main を呼ぶ。
   - 作業場所は argv[1]（AltoActivity が渡す内部ストレージの Documents/altorb）。許可が無ければ頼む
   - args.txt の各行を altospin の引数にする（無ければ st72.dsk）
   - 標準出力と標準エラーを altorb.log に書き、終わるときに中身があれば画面に出す
   - ROM やディスクが無ければ、置き場所を画面で知らせ、置いてから「Check again」で続ける
   - altospin は大きなスタックのスレッドで動かす（SDL のスレッドのスタックは小さい）。
     Spinel の実行時ライブラリーは sp_fiber.c を SP_MAIN_STACK_IN_PLACE でコンパイルする（build_apk.sh）:
     プログラムを mmap した別のスタックで動かすと、そこから SDL が JNI で Java を呼んだとき ART が落ちる
   - 落ちたときは、シグナルと呼び出しの履歴を logcat（タグ altospin）に書く
   ROM もディスクも無い初めての起動は、SetupActivity（Java）が先に引き受ける */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <sys/stat.h>
#include <android/log.h>
#include <jni.h>
#include "SDL.h"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, "altospin", __VA_ARGS__)

extern int spinel_main(int argc, char **argv);

static char g_dir[1024];
static char *g_av[64];
static int g_ac;
static int g_ret;

static void show(const char *title, const char *msg) {
  SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_ERROR, title, msg, NULL);
}

static void show_log(void) {
  static char buf[4096];
  fflush(stdout); fflush(stderr);
  FILE *f = fopen("altorb.log", "r");
  if (!f) return;
  size_t n = fread(buf, 1, sizeof buf - 1, f);
  fclose(f);
  buf[n] = 0;
  if (n > 0 && g_ret != 0) show("altorb", buf);
}

static void at_exit(void) { show_log(); }

/* 落ちたときの記録 */
#include <signal.h>
#include <unwind.h>
#include <dlfcn.h>
#include <ucontext.h>
static _Unwind_Reason_Code bt_cb(struct _Unwind_Context *c, void *arg) {
  int *n = (int *)arg; uintptr_t pc = _Unwind_GetIP(c);
  Dl_info di; if (pc && dladdr((void *)pc, &di))
    LOGI("  #%d %p %s+%lx (%s)", *n, (void *)pc, di.dli_sname ? di.dli_sname : "?",
         (unsigned long)(pc - (uintptr_t)(di.dli_sname ? di.dli_saddr : di.dli_fbase)), di.dli_fname);
  return ++*n > 40 ? _URC_END_OF_STACK : _URC_NO_REASON;
}
static void fault(int sig, siginfo_t *si, void *uc) {
  ucontext_t *u = (ucontext_t *)uc;
#if defined(__x86_64__)
  uintptr_t pc = u->uc_mcontext.gregs[REG_RIP];
#elif defined(__aarch64__)
  uintptr_t pc = u->uc_mcontext.pc;
#endif
  Dl_info di; dladdr((void *)pc, &di);
  LOGI("signal %d addr %p pc %p %s+%lx", sig, si->si_addr, (void *)pc, di.dli_sname ? di.dli_sname : "?",
       (unsigned long)(pc - (uintptr_t)(di.dli_sname ? di.dli_saddr : di.dli_fbase)));
  int n = 0; _Unwind_Backtrace(bt_cb, &n);
  signal(sig, SIG_DFL); raise(sig);
}
static void *run(void *arg) {
  { stack_t ss; ss.ss_sp = malloc(65536); ss.ss_size = 65536; ss.ss_flags = 0; sigaltstack(&ss, NULL);
    struct sigaction sa; memset(&sa, 0, sizeof sa); sa.sa_sigaction = fault; sa.sa_flags = SA_SIGINFO | SA_ONSTACK;
    sigaction(SIGSEGV, &sa, NULL); sigaction(SIGBUS, &sa, NULL); }
  (void)arg;
  LOGI("spinel_main start (argc=%d)", g_ac);
  g_ret = spinel_main(g_ac, g_av);
  LOGI("spinel_main returned %d", g_ret);
  return NULL;
}

static int exists(const char *p) { struct stat st; return stat(p, &st) == 0; }

/* ボタン二つの問い。1 = 左（もう一度）, 0 = 右（やめる） */
/* ボタン 3 つ: 押したボタンの番号（0, 1, 2）。閉じられたら 2 */
static int ask3(const char *title, const char *msg, const char *b0, const char *b1, const char *b2) {
  const SDL_MessageBoxButtonData b[3] = {
    { SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT, 0, b0 },
    { 0, 1, b1 },
    { SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT, 2, b2 },
  };
  const SDL_MessageBoxData d = { SDL_MESSAGEBOX_INFORMATION, NULL, title, msg, 3, b, NULL };
  int id = 2;
  if (SDL_ShowMessageBox(&d, &id) < 0) return 2;
  return id < 0 ? 2 : id;
}

static int ask(const char *title, const char *msg, const char *again, const char *quit) {
  const SDL_MessageBoxButtonData b[2] = {
    { SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT, 1, again },
    { SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT, 0, quit },
  };
  const SDL_MessageBoxData d = { SDL_MESSAGEBOX_INFORMATION, NULL, title, msg, 2, b, NULL };
  int id = 0;
  if (SDL_ShowMessageBox(&d, &id) < 0) return 0;
  return id == 1;
}

/* AltoActivity（Java）の hasStorageAccess / requestStorageAccess を呼ぶ */
static int java_call(const char *name, const char *sig) {
  JNIEnv *env = (JNIEnv *)SDL_AndroidGetJNIEnv();
  jobject act = (jobject)SDL_AndroidGetActivity();
  if (!env || !act) return 0;
  jclass c = (*env)->GetObjectClass(env, act);
  jmethodID m = (*env)->GetMethodID(env, c, name, sig);
  int r = 0;
  if (m) {
    if (sig[2] == 'Z') r = (*env)->CallBooleanMethod(env, act, m);
    else (*env)->CallVoidMethod(env, act, m);
  }
  if ((*env)->ExceptionCheck(env)) { (*env)->ExceptionClear(env); r = 0; }
  (*env)->DeleteLocalRef(env, c);
  (*env)->DeleteLocalRef(env, act);
  return r;
}

int SDL_main(int argc, char **argv) {
  static char rom[1100], line[1024], msg[4096];
  /* 置き場所: AltoActivity が渡す Documents/altorb。読み書きの許可が無ければ頼む */
  const char *dir = argc > 1 ? argv[1] : SDL_AndroidGetExternalStoragePath();
  if (!dir) { show("altorb", "No storage folder."); return 1; }
  snprintf(g_dir, sizeof g_dir, "%s", dir);
  if (argc > 1) {
    while (!java_call("hasStorageAccess", "()Z")) {
      java_call("requestStorageAccess", "()V");
      snprintf(msg, sizeof msg,
               "altorb reads the ROM and the disk from\n%s\n\n"
               "Allow access to files (\"All files access\" on Android 11 and later),\n"
               "then come back and tap Continue.", g_dir);
      if (!ask("altorb: file access", msg, "Continue", "Quit")) return 1;
    }
    mkdir(g_dir, 0777);
  }
  LOGI("dir %s", g_dir);
  if (chdir(g_dir) != 0) { snprintf(msg, sizeof msg, "Cannot use the folder\n%s", g_dir); show("altorb", msg); return 1; }
  snprintf(rom, sizeof rom, "%s/ROM", g_dir);
  setenv("ALTORB_ROM", rom, 1);
  setenv("HOME", g_dir, 1);
  freopen("altorb.log", "w", stdout);
  freopen("altorb.log", "a", stderr);
  setvbuf(stderr, NULL, _IONBF, 0);

again:
  g_ac = 0;
  g_av[g_ac++] = "altospin";
  const char *disk = "st72.dsk";
  const char *state = NULL;
  int has_args = 0;
  FILE *f = fopen("args.txt", "r");
  if (f) {
    has_args = 1;
    while (g_ac < 63 && fgets(line, sizeof line, f)) {
      size_t l = strlen(line);
      while (l > 0 && (line[l - 1] == '\n' || line[l - 1] == '\r' || line[l - 1] == ' ')) line[--l] = 0;
      if (l == 0) continue;
      g_av[g_ac++] = strdup(line);
    }
    fclose(f);
    /* ディスクは "--" で始まらず、直前が値を取るオプションでない最初の語（--cmd などの値は飛ばす） */
    disk = NULL;
    for (int i = 1; i < g_ac; i++) {
      const char *a = g_av[i];
      if (a[0] == '-' && a[1] == '-') {
        if (!strcmp(a, "--state") && i + 1 < g_ac) state = g_av[i + 1];
        if (!strcmp(a, "--cmd") || !strcmp(a, "--state") || !strcmp(a, "--date") || !strcmp(a, "--scale") ||
            !strcmp(a, "--clock-year") ||
            !strcmp(a, "--buttons")) i++;
        continue;
      }
      disk = a; break;
    }
  } else {
    g_av[g_ac++] = "st72.dsk";
  }
  g_av[g_ac] = NULL;

  /* args.txt が指すファイルが無い（消した、名前を変えた）: 別の起動か、ディスクの準備か */
  static char state_dsk[1100];
  const char *gone = NULL;
  if (state) {
    snprintf(state_dsk, sizeof state_dsk, "%s.dsk", state);
    gone = !exists(state) ? state : !exists(state_dsk) ? state_dsk : NULL;
  } else if (has_args && disk && !exists(disk)) gone = disk;
  if (exists(rom) && gone) {
    snprintf(msg, sizeof msg,
             "args.txt starts altorb with a file that is not in\n%s:\n\n  %s\n\n"
             "Start another (the first of the prepared ones that is there),\n"
             "or set up the disks.", g_dir, gone);
    int r = ask3("altorb: file not found", msg, "Start another", "Set up disks ...", "Quit");
    if (r == 0 && java_call("resetArgs", "()Z")) goto again;
    if (r != 2) java_call("openSetupAfter", "()V");     /* 起動できるものが一つも無いときも、準備の画面へ */
    return 0;
  }

  if (!exists(rom) || (disk && !exists(disk))) {
    snprintf(msg, sizeof msg,
             "Put these in\n%s\n(with the Files app, or from a PC)\n\n"
             "  ROM/        the ROM folder of altorb%s\n"
             "  %s%s\n"
             "  args.txt    (optional) one argument per line,\n"
             "              e.g. xmsmall.dsk44 / --cmd / resume xmsmall.boot\n",
             g_dir, exists(rom) ? " (found)" : " (missing)",
             disk ? disk : "the disk", disk ? (exists(disk) ? "  (found)" : "  (missing)") : "");
    if (!ask("altorb: files needed", msg, "Check again", "Quit")) return 1;
    goto again;
  }

  atexit(at_exit);
  g_ret = 1;      /* altospin が exit で終えたとき（ファイルが無いなど）も、at_exit で altorb.log を見せる */
  pthread_attr_t attr;
  pthread_attr_init(&attr);
  pthread_attr_setstacksize(&attr, 64u << 20);
  pthread_t th;
  if (pthread_create(&th, &attr, run, NULL) != 0) { g_ret = spinel_main(g_ac, g_av); }
  else pthread_join(th, NULL);
  show_log();
  return g_ret;
}
