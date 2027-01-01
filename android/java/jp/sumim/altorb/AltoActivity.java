package jp.sumim.altorb;

import android.Manifest;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.provider.Settings;
import android.text.InputType;
import android.text.TextUtils;
import android.widget.EditText;

import org.libsdl.app.SDLActivity;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Comparator;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/* altospin の窓。SDL の SDLActivity に、置き場所のフォルダと、右上のメニューを足す。
   置き場所は内部ストレージの Documents/altorb（ファイルアプリから見えて、そのまま置ける）。
   altospin はふつうのファイルの道筋で ROM とディスクを読み書きするので、
   Android 11 以降は「すべてのファイルへのアクセス」、それより前は保存領域の読み書きの許可を頼む。

   メニュー（altospin の画面の右上のボタンで開く。Android 標準のダイアログ）
     Start with ...   今の args.txt・これまでの履歴（args_history.txt）・用意した組み合わせ（ディスクがあるものだけ）
                      から選ぶか、書き換えて、それで起動し直す
     Saved states     フォルダの .state を新しい順に並べ、選んだもので起動し直す
     Manuals          altorb のマニュアル（docs/*.md）と android/readme を、図も込みで見る（表示の言語の版）
     日本語で表示 / Show in English   メニュー・ダイアログ・マニュアルの言語を切り替える（覚えておく）
     Set up disks ... 終えて SetupActivity を開く（まだ作っていないディスクを作る）
     Quit             終える（戻るボタンと同じ。ディスクの変更は書き戻す）
     About            版と許諾
   起動し直すときは、altospin にふつうに終えてもらい（ディスクを書き戻す）、別のプロセスの RestartActivity に
   開き直してもらう。Spinel の実行時ライブラリーは 1 つのプロセスで 2 回は始められないため */
public class AltoActivity extends SDLActivity {
    static final String[][] PRESETS = {
        { "Smalltalk-72", "st72.dsk", "--cmd", "RESUME SMALL.SV" },
        { "SHAZAM", "shazam.dsk", "--cmd", "RAMLOAD/N NLRGCODE.MB/F 20/S 0/V", "--cmd", "RESUME ASMALL.SV" },
        { "Pygmalion", "pygmalion.dsk", "--cmd", "RESUME PYGMALION.SV" },
        { "Pygmalion (620 lines)", "pygmalion.dsk", "--cmd", "RESUME PYG620.SV" },
        { "Smalltalk-74", "--state", "st74fix.state", "--clock-year", "1977" },
        { "Smalltalk-76", "xmsmall.dsk44", "--cmd", "resume xmsmall.boot" },
        { "Smalltalk-80", "st80.dsk44", "--cmd", "@load.cm@" },
    };

    static volatile int request;            /* altospin への頼み: 1 = 終える（altospin が takeRequest で読む） */
    static boolean restart;                 /* 終えたあと開き直す */
    static boolean toSetup;                 /* 開き直すのは SetupActivity（メニューの Set up disks ...） */

    /* SDL_main の引数: 置き場所のフォルダ */
    @Override
    protected String[] getArguments() {
        return new String[] { dataDir() };
    }

    /* 終えたら、プロセスごと終える。Spinel の実行時ライブラリーは 1 つのプロセスで 2 回は始められないので、
       プロセスが残ったまま次に開くと、すぐ落ちる。起動し直すときは RestartActivity（別のプロセス）に頼む */
    @Override
    protected void onDestroy() {
        super.onDestroy();
        if (isFinishing()) {
            if (restart) {
                Intent i = new Intent(this, RestartActivity.class);
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                i.putExtra("setup", toSetup);
                startActivity(i);
            }
            System.exit(0);
        }
    }

    public static String dataDir() {
        File docs = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS);
        return new File(docs, "altorb").getAbsolutePath();
    }

    /* 置き場所を読み書きしてよいか（android_main.c から JNI で呼ぶ） */
    public boolean hasStorageAccess() {
        if (Build.VERSION.SDK_INT >= 30) return Environment.isExternalStorageManager();
        if (Build.VERSION.SDK_INT >= 23)
            return checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED;
        return true;
    }

    /* 許可を頼む画面を出す（android_main.c から JNI で呼ぶ。UI のスレッドに回す） */
    public void requestStorageAccess() {
        runOnUiThread(new Runnable() {
            @Override public void run() {
                if (Build.VERSION.SDK_INT >= 30) {
                    try {
                        startActivity(new Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                                                 Uri.parse("package:" + getPackageName())));
                    } catch (Exception e) {
                        startActivity(new Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION));
                    }
                } else if (Build.VERSION.SDK_INT >= 23) {
                    requestPermissions(new String[] { Manifest.permission.READ_EXTERNAL_STORAGE,
                                                      Manifest.permission.WRITE_EXTERNAL_STORAGE }, 1);
                }
            }
        });
    }

    /* altospin が毎フレーム呼ぶ: 頼みがあれば返して消す */
    public int takeRequest() {
        int r = request;
        request = 0;
        return r;
    }

    // ---------------- メニュー ----------------

    /* 右上のボタンで、altospin から JNI で呼ぶ */
    public void showMenu() {
        runOnUiThread(new Runnable() {
            @Override public void run() {
                String[] items = { t("Start with ...", "起動の設定 ..."), t("Saved states", "保存した状態"),
                                   t("Manuals", "マニュアル"), t("Set up disks ...", "ディスクの準備 ..."),
                                   t("日本語で表示", "Show in English"), t("Quit", "終了"), t("About", "このアプリについて") };
                new AlertDialog.Builder(AltoActivity.this)
                    .setItems(items, (d, which) -> {
                        if (which == 0) startWithMenu();
                        else if (which == 1) statesMenu();
                        else if (which == 2) manualsMenu();
                        else if (which == 3) { toSetup = true; restart = true; request = 1; }
                        else if (which == 4) { setLang(ja() ? "en" : "ja"); showMenu(); }
                        else if (which == 5) request = 1;
                        else about();
                    })
                    .show();
            }
        });
    }

    File dir() { return new File(dataDir()); }

    /* 表示の言語（メニューの「日本語で表示 / Show in English」で切り替える。初めは端末の言語）。SetupActivity も使う */
    static String lang(android.content.Context c) {
        String l = c.getSharedPreferences("altospin", 0).getString("lang", "");
        return !l.isEmpty() ? l : Locale.getDefault().getLanguage().equals("ja") ? "ja" : "en";
    }
    void setLang(String l) { getSharedPreferences("altospin", 0).edit().putString("lang", l).apply(); }
    boolean ja() { return lang(this).equals("ja"); }
    String t(String en, String ja) { return ja() ? ja : en; }

    /* 引数の並び（1 行に 1 つ）を 1 行で見せる */
    static String show(List<String> args) {
        StringBuilder b = new StringBuilder();
        for (String a : args) {
            if (b.length() > 0) b.append(' ');
            b.append(a.contains(" ") ? "\"" + a + "\"" : a);
        }
        return b.toString();
    }

    static List<String> lines(String s) {
        List<String> out = new ArrayList<>();
        for (String l : s.split("\r?\n")) { l = l.trim(); if (!l.isEmpty()) out.add(l); }
        return out;
    }

    String read(File f) {
        try (FileInputStream in = new FileInputStream(f)) {
            byte[] b = new byte[(int) f.length()];
            int n = 0;
            while (n < b.length) { int k = in.read(b, n, b.length - n); if (k < 0) break; n += k; }
            return new String(b, 0, n, StandardCharsets.UTF_8);
        } catch (Exception e) { return ""; }
    }

    void write(File f, String s) {
        try (FileOutputStream out = new FileOutputStream(f)) { out.write(s.getBytes(StandardCharsets.UTF_8)); }
        catch (Exception e) { }
    }

    List<String> currentArgs() {
        File f = new File(dir(), "args.txt");
        return f.exists() ? lines(read(f)) : new ArrayList<>(Arrays.asList("st72.dsk"));
    }

    /* 履歴: 1 行が 1 つの起動（引数はタブで区切る）。新しいものが上、20 まで */
    List<List<String>> history() {
        List<List<String>> out = new ArrayList<>();
        for (String l : read(new File(dir(), "args_history.txt")).split("\r?\n")) {
            if (l.trim().isEmpty()) continue;
            out.add(new ArrayList<>(Arrays.asList(l.split("\t"))));
        }
        return out;
    }

    /* この引数で起動し直す: args.txt に書き、履歴の先頭に足して、altospin に終えてもらう */
    void restartWith(List<String> args) {
        write(new File(dir(), "args.txt"), TextUtils.join("\n", args) + "\n");
        List<List<String>> h = history();
        h.removeIf(e -> e.equals(args));
        h.add(0, args);
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < h.size() && i < 20; i++) b.append(TextUtils.join("\t", h.get(i))).append('\n');
        write(new File(dir(), "args_history.txt"), b.toString());
        restart = true;
        request = 1;
    }

    /* args.txt の起動に要るファイルが無いとき（android_main.c から JNI で呼ぶ）: 用意した組み合わせのうち
       ファイルがそろっている最初のものを args.txt に書く。一つも無ければ args.txt を消して false */
    public boolean resetArgs() {
        for (String[] p : PRESETS) {
            String f = p[1].startsWith("--") ? p[2] : p[1];
            if (!new File(dir(), f).exists()) continue;
            if (p[1].equals("--state") && !new File(dir(), f + ".dsk").exists()) continue;
            write(new File(dir(), "args.txt"), TextUtils.join("\n", Arrays.asList(p).subList(1, p.length)) + "\n");
            return true;
        }
        new File(dir(), "args.txt").delete();
        return false;
    }

    /* 終えたあと SetupActivity を開く（android_main.c から JNI で呼ぶ。そのあと SDL_main が終わる） */
    public void openSetupAfter() {
        toSetup = true;
        restart = true;
    }

    void startWithMenu() {
        final List<List<String>> choices = new ArrayList<>();
        final List<String> labels = new ArrayList<>();
        final List<String> cur = currentArgs();
        choices.add(cur); labels.add(t("Now: ", "今: ") + show(cur));
        for (List<String> h : history()) {
            if (h.equals(cur)) continue;
            choices.add(h); labels.add(show(h));
        }
        for (String[] p : PRESETS) {
            if (!new File(dir(), p[1].startsWith("--") ? p[2] : p[1]).exists()) continue;
            List<String> a = new ArrayList<>(Arrays.asList(p).subList(1, p.length));
            if (choices.contains(a)) continue;
            choices.add(a); labels.add(p[0] + ": " + show(a));
        }
        labels.add(t("Edit ...", "書き換える ..."));
        new AlertDialog.Builder(this)
            .setTitle(t("Start with", "起動の設定"))
            .setItems(labels.toArray(new String[0]), (d, which) -> {
                if (which < choices.size()) restartWith(choices.get(which));
                else editArgs(cur);
            })
            .show();
    }

    void editArgs(List<String> cur) {
        final EditText e = new EditText(this);
        e.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        e.setSingleLine(false);
        e.setText(TextUtils.join("\n", cur));
        new AlertDialog.Builder(this)
            .setTitle(t("Arguments (one per line)", "引数（1 行に 1 つ）"))
            .setView(e)
            .setPositiveButton(t("Start", "起動"), (d, w) -> {
                List<String> a = lines(e.getText().toString());
                if (!a.isEmpty()) restartWith(a);
            })
            .setNegativeButton(t("Cancel", "やめる"), null)
            .show();
    }

    void statesMenu() {
        File[] fs = dir().listFiles((d, n) -> n.endsWith(".state"));
        if (fs == null || fs.length == 0) {
            new AlertDialog.Builder(this).setTitle(t("Saved states", "保存した状態"))
                .setMessage(t("No saved states yet. SAVE (the button at the bottom) saves one.", "保存した状態はまだありません。下の SAVE で保存できます。"))
                .setPositiveButton("OK", null).show();
            return;
        }
        Arrays.sort(fs, Comparator.comparingLong(File::lastModified).reversed());
        final File[] files = fs;
        String[] labels = new String[fs.length];
        SimpleDateFormat f = new SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.US);
        for (int i = 0; i < fs.length; i++) labels[i] = fs[i].getName() + "   (" + f.format(new Date(fs[i].lastModified())) + ")";
        new AlertDialog.Builder(this)
            .setTitle(t("Start from a saved state", "保存した状態から起動"))
            .setItems(labels, (d, which) -> restartWith(new ArrayList<>(Arrays.asList("--state", files[which].getName()))))
            .show();
    }

    // ---------------- マニュアル ----------------
    // assets/docs/ に docs/*.md と docs/img/、android/readme(_ja).txt を android_readme(_ja).txt として置く
    // （build_apk.sh）。assets/viewer.html に Markdown の文字列を埋めて WebView で見せる（marked が HTML にする）。
    // 中のリンク: 別の .md はこの窓で開き、http(s) はブラウザーで開く。戻るボタンで前の文書へ、最初の文書なら閉じる

    static final String[][] MANUALS = {
        { "Reading them on Android / Android での読み替え", "android" },
        { "Smalltalk-72", "st72" }, { "SHAZAM", "shazam" }, { "Pygmalion", "pygmalion" }, { "Smalltalk-74", "st74" }, { "Smalltalk-76", "st76" }, { "Smalltalk-80", "st80" },
        { "altorb for Android", "android_readme" }, { "Licences / ライセンス", "notices" },
    };
    android.app.Dialog docDialog;
    android.webkit.WebView docView;
    final java.util.ArrayList<String> docStack = new java.util.ArrayList<>();

    void manualsMenu() {
        final boolean ja = ja();
        String[] labels = new String[MANUALS.length];
        for (int i = 0; i < MANUALS.length; i++) labels[i] = MANUALS[i][0];
        new AlertDialog.Builder(this)
            .setTitle(ja ? "マニュアル" : "Manuals")
            .setItems(labels, (d, which) -> {
                String n = MANUALS[which][1];
                openDoc(n.equals("notices") ? "notices.txt"
                        : n.equals("android_readme") ? n + (ja ? "_ja.txt" : ".txt") : n + (ja ? "_ja.md" : ".md"));
            })
            .show();
    }

    String asset(String name) {
        try (java.io.InputStream in = getAssets().open(name)) {
            java.io.ByteArrayOutputStream b = new java.io.ByteArrayOutputStream();
            byte[] buf = new byte[65536];
            int n;
            while ((n = in.read(buf)) > 0) b.write(buf, 0, n);
            return new String(b.toByteArray(), StandardCharsets.UTF_8);
        } catch (Exception e) { return null; }
    }

    void openDoc(String name) {
        if (docDialog == null) {
            docDialog = new android.app.Dialog(this, android.R.style.Theme_DeviceDefault_Light_NoActionBar);
            docView = new android.webkit.WebView(this);
            docView.getSettings().setJavaScriptEnabled(true);
            docView.getSettings().setBuiltInZoomControls(true);
            docView.getSettings().setDisplayZoomControls(false);
            docView.setWebViewClient(new android.webkit.WebViewClient() {
                @Override public boolean shouldOverrideUrlLoading(android.webkit.WebView v, String url) {
                    String base = "file:///android_asset/docs/";
                    if (url.startsWith(base) && url.endsWith(".md")) { showDoc(url.substring(base.length()), true); return true; }
                    // マニュアルから android/readme へのリンク（GitHub での道筋 ../android/readme.txt）
                    if (url.endsWith("/android/readme.txt")) { showDoc("android_readme.txt", true); return true; }
                    if (url.endsWith("/android/readme_ja.txt")) { showDoc("android_readme_ja.txt", true); return true; }
                    if (url.startsWith("http://") || url.startsWith("https://")) {
                        try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(url))); } catch (Exception e) { }
                        return true;
                    }
                    return false;
                }
            });
            docDialog.setContentView(docView);
            docDialog.setOnKeyListener((d, code, ev) -> {
                if (code != android.view.KeyEvent.KEYCODE_BACK || ev.getAction() != android.view.KeyEvent.ACTION_UP) return false;
                if (docStack.size() > 1) { docStack.remove(docStack.size() - 1); showDoc(docStack.remove(docStack.size() - 1), true); }
                else d.dismiss();
                return true;
            });
            docDialog.setOnDismissListener(d -> docStack.clear());
        }
        docStack.clear();
        showDoc(name, true);
        docDialog.show();
    }

    void showDoc(String name, boolean push) {
        String text = asset("docs/" + name), page = asset("viewer.html");
        if (text == null || page == null) return;
        if (push) docStack.add(name);
        page = page.replace("MARKDOWN", org.json.JSONObject.quote(text)).replace("TEXT ?", name.endsWith(".txt") ? "true ?" : "false ?");
        docView.loadDataWithBaseURL("file:///android_asset/docs/", page, "text/html", "UTF-8", null);
    }

    void about() {
        new AlertDialog.Builder(this)
            .setTitle("altorb")
            .setMessage("altorb for Android " + version() + "\n\n"
                + t("A Xerox Alto emulator. Inside is altospin: altorb (written in Ruby) compiled with Spinel.\n",
                    "Xerox Alto のエミュレーター。中身は altospin（Ruby で書いた altorb を Spinel でコンパイルしたもの）です。\n")
                + "https://github.com/sumim/altorb\n\n"
                + t("Files: ", "ファイル: ") + dataDir() + "\n\n"
                + t("Uses Spinel's runtime and mruby (MIT license), SDL 2 (zlib license), marked (MIT license) and the 6x13B font of X11 misc-fixed (public domain): see Licences.\n"
                    + "No Xerox software is included; the setup downloads the ROMs and disks into the folder above.",
                    "Spinel の実行時ライブラリーと mruby（MIT ライセンス）、SDL 2（zlib ライセンス）、marked（MIT ライセンス）、X11 misc-fixed の 6x13B 字体（パブリックドメイン）を使っています（「ライセンス」を参照）。\n"
                    + "Xerox のソフトウェアは含みません。ROM とディスクは setup が上のフォルダにダウンロードします。"))
            .setPositiveButton("OK", null)
            .setNeutralButton(t("Licences", "ライセンス"), (d, w) -> openDoc("notices.txt"))
            .show();
    }

    String version() {
        try { return getPackageManager().getPackageInfo(getPackageName(), 0).versionName; } catch (Exception e) { return ""; }
    }
}
