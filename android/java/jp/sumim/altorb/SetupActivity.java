package jp.sumim.altorb;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Typeface;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.List;

/* 初めての起動（と、メニューの Set up disks ...）: setup.rb に当たることをする画面。アプリのランチャーはここ。
   1. 置き場所（Documents/altorb）を読み書きする許可を頼む
   2. ROM とディスクがそろっていれば、すぐ AltoActivity を開く
   3. そろっていなければ、作るものを選ばせて:
      ・ROM と元のディスクをダウンロードする（fetch.rb と同じところから。assets/fetch.txt は build_apk.sh が
        fetch_list.rb から書き出した「種類 名前 SHA-256 URL」の行。SHA-256 を照合する）
      ・libsetupspin.so（spinel/setupspin.rb を Spinel でコンパイルした実行ファイル）を別のプロセスで動かす。
        手順は setup/make.rb（PC の setup.rb と同じ）。altorb のファイル（setup/ と st72samples/）は assets から写す
      ・できたら args.txt（無ければ）を書き、AltoActivity を開く */
public class SetupActivity extends Activity {
    static final String[][] ITEMS = {      // 名前, 見せる名前, 元のディスク
        { "st72", "Smalltalk-72  (st72.dsk)", "animation.dsk" },
        { "shazam", "SHAZAM, the Smalltalk-72 animation system  (shazam.dsk)", "animation.dsk" },
        { "pygmalion", "Pygmalion, D. C. Smith's icon-based programming  (pygmalion.dsk)", "animation.dsk" },
        { "st74", "Smalltalk-74, as left on October 6, 1977  (st74fix.state)", "st76boot.dsk" },
        { "st76", "Smalltalk-76  (xmsmall.dsk44)", "xmsmall.dsk" },
        { "st80", "Smalltalk-80  (st80.dsk44)", "asprstlk.dsk" },
    };
    static final String[] MADE = { "st72.dsk", "shazam.dsk", "pygmalion.dsk", "st74fix.state", "xmsmall.dsk44", "st80.dsk44" };

    TextView log;
    ScrollView scroll;
    Button start, open;
    CheckBox[] boxes = new CheckBox[ITEMS.length];
    boolean running;

    File dir() { return new File(AltoActivity.dataDir()); }
    String t(String en, String ja) { return AltoActivity.lang(this).equals("ja") ? ja : en; }   // 表示の言語（AltoActivity）

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        boolean manual = getIntent().getBooleanExtra("manual", false);
        if (!manual && hasAccess() && ready()) { openAlto(); return; }
        build();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (!running && start != null) refresh();
    }

    boolean hasAccess() {
        if (Build.VERSION.SDK_INT >= 30) return android.os.Environment.isExternalStorageManager();
        if (Build.VERSION.SDK_INT >= 23)
            return checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) == android.content.pm.PackageManager.PERMISSION_GRANTED;
        return true;
    }

    /* 動かせるものがある: ROM と、できたディスクのどれか */
    boolean ready() {
        if (!new File(dir(), "ROM/ACSOURCE.NEW").exists()) return false;
        for (String m : MADE) if (new File(dir(), m).exists()) return true;
        return false;
    }

    void openAlto() {
        startActivity(new Intent(this, AltoActivity.class));
        finish();
    }

    // ---------------- 画面 ----------------

    void build() {
        LinearLayout v = new LinearLayout(this);
        v.setOrientation(LinearLayout.VERTICAL);
        int pad = (int) (16 * getResources().getDisplayMetrics().density);
        v.setPadding(pad, pad, pad, pad);
        TextView title = new TextView(this);
        title.setText(t("altorb: prepare the disks", "altorb: ディスクの準備"));
        title.setTextSize(20);
        v.addView(title);
        TextView info = new TextView(this);
        info.setText(t("This downloads the Alto ROMs and the original disks (Xerox's, from Contralto2 and alto_files on "
            + "GitHub) and makes the disks to run, as altorb's setup does on a PC. It takes a few minutes. "
            + "Files: ", "Alto の ROM と元のディスク（Xerox のもの。GitHub の Contralto2 と alto_files から）をダウンロードし、"
            + "PC の altorb の setup と同じ手順で、動かすディスクを作ります。数分かかります。ファイルの場所: ") + dir());
        v.addView(info);
        for (int i = 0; i < ITEMS.length; i++) {
            boxes[i] = new CheckBox(this);
            boxes[i].setText(ITEMS[i][1]);
            boxes[i].setChecked(true);
            v.addView(boxes[i]);
        }
        start = new Button(this);
        start.setOnClickListener(x -> go());
        v.addView(start);
        open = new Button(this);
        open.setText(t("Start altorb", "altorb を開く"));
        open.setOnClickListener(x -> openAlto());
        v.addView(open);
        log = new TextView(this);
        log.setTypeface(Typeface.MONOSPACE);
        log.setTextSize(11);
        log.setTextIsSelectable(true);
        v.addView(log);
        scroll = new ScrollView(this);
        scroll.addView(v);
        setContentView(scroll);
        refresh();
    }

    /* 許可の有無・できているものに合わせて、ボタンと選択肢を直す */
    void refresh() {
        boolean access = hasAccess();
        for (int i = 0; i < ITEMS.length; i++) {
            boolean made = access && new File(dir(), MADE[i]).exists();
            boxes[i].setEnabled(access && !made && !running);
            if (made) { boxes[i].setChecked(false); boxes[i].setText(ITEMS[i][1] + t("  - already made", "  （作成済み）")); }
        }
        start.setEnabled(!running);
        start.setText(access ? t("Download and make the disks", "ダウンロードしてディスクを作る")
                             : t("Allow access to files first", "まずファイルへのアクセスを許可する"));
        open.setVisibility(access && ready() && !running ? View.VISIBLE : View.GONE);
    }

    void say(String s) {
        runOnUiThread(() -> {
            log.append(s + "\n");
            scroll.post(() -> scroll.fullScroll(View.FOCUS_DOWN));
        });
    }

    void go() {
        if (!hasAccess()) {
            if (Build.VERSION.SDK_INT >= 30) {
                try {
                    startActivity(new Intent(android.provider.Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                                             android.net.Uri.parse("package:" + getPackageName())));
                } catch (Exception e) {
                    startActivity(new Intent(android.provider.Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION));
                }
            } else if (Build.VERSION.SDK_INT >= 23) {
                requestPermissions(new String[] { android.Manifest.permission.READ_EXTERNAL_STORAGE,
                                                  android.Manifest.permission.WRITE_EXTERNAL_STORAGE }, 1);
            }
            return;
        }
        final List<String> names = new ArrayList<>();
        for (int i = 0; i < ITEMS.length; i++) if (boxes[i].isChecked() && boxes[i].isEnabled()) names.add(ITEMS[i][0]);
        if (names.isEmpty()) { say(t("Nothing chosen.", "何も選ばれていません。")); return; }
        running = true;
        refresh();
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        new Thread(() -> {
            boolean ok = false;
            try {
                ok = work(names);
            } catch (Exception e) {
                say("ERROR: " + e);
            }
            final boolean done = ok;
            runOnUiThread(() -> {
                running = false;
                getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                refresh();
                say(done ? t("\nDone. Tap \"Start altorb\".", "\n終わりました。「altorb を開く」を押してください。")
                         : t("\nStopped. Fix what the message says and try again.", "\n止まりました。メッセージのとおりに直して、もう一度試してください。"));
            });
        }).start();
    }

    // ---------------- 仕事 ----------------

    boolean work(List<String> names) throws Exception {
        File d = dir();
        d.mkdirs();
        // 1. ダウンロード（ROM はいつも。ディスクは選んだものが要るものだけ）
        List<String> disks = new ArrayList<>();
        for (int i = 0; i < ITEMS.length; i++) if (names.contains(ITEMS[i][0]) && !disks.contains(ITEMS[i][2])) disks.add(ITEMS[i][2]);
        int got = 0, kept = 0;
        for (String line : readAsset("fetch.txt").split("\n")) {
            String[] f = line.trim().split(" ");
            if (f.length != 4) continue;
            String kind = f[0], name = f[1], sha = f[2], url = f[3];
            if (kind.equals("disk") && !disks.contains(name)) continue;
            File out = new File(d, name);
            if (out.exists() && (kind.equals("disk") || sha.equals(sha256(out)))) { kept++; continue; }
            if (kind.equals("disk")) say("Downloading " + name + " ...");
            byte[] data = download(url);
            if (!sha.equals(hex(MessageDigest.getInstance("SHA-256").digest(data)))) {
                say("ERROR: checksum mismatch: " + name + " (the file on GitHub is not the expected one)");
                return false;
            }
            out.getParentFile().mkdirs();
            try (OutputStream o = new FileOutputStream(out)) { o.write(data); }
            got++;
        }
        say("Downloaded " + got + " files (" + kept + " already here).");
        // 2. altorb のファイル（setup/ と st72samples/）を写す
        File data = new File(getFilesDir(), "setupdata");
        for (String sub : new String[] { "setup", "st72samples", "pygmalion/source" }) {
            File to = new File(data, sub);
            to.mkdirs();
            String[] list = getAssets().list(sub);
            if (list == null) continue;
            for (String n : list) {
                try (InputStream in = getAssets().open(sub + "/" + n); OutputStream o = new FileOutputStream(new File(to, n))) {
                    copy(in, o);
                }
            }
        }
        // 3. setupspin を別のプロセスで
        List<String> cmd = new ArrayList<>();
        cmd.add(getApplicationInfo().nativeLibraryDir + "/libsetupspin.so");
        cmd.add(d.getAbsolutePath());
        cmd.add(data.getAbsolutePath());
        cmd.addAll(names);
        ProcessBuilder pb = new ProcessBuilder(cmd);
        pb.directory(d);
        pb.redirectErrorStream(true);
        pb.environment().put("ALTORB_ROM", new File(d, "ROM").getAbsolutePath());
        pb.environment().put("HOME", d.getAbsolutePath());
        say("Making: " + String.valueOf(names) + " (about a minute or more)");
        Process p = pb.start();
        boolean err = false;
        try (BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream(), StandardCharsets.UTF_8))) {
            String l;
            while ((l = r.readLine()) != null) {
                if (l.startsWith("ERROR: ")) err = true;
                if (l.startsWith("WARNING: linker:")) continue;   // Android 7 の linker が PIE の印に一言いう（害はない）
                say(l);
            }
        }
        int rc = p.waitFor();
        if (rc != 0 || err) return false;
        // 4. args.txt が無ければ、できたものの最初で起動するように書く
        File args = new File(d, "args.txt");
        if (!args.exists()) {
            for (String[] pr : AltoActivity.PRESETS) {
                if (!new File(d, pr[1].startsWith("--") ? pr[2] : pr[1]).exists()) continue;
                StringBuilder s = new StringBuilder();
                for (int i = 1; i < pr.length; i++) s.append(pr[i]).append('\n');
                try (OutputStream o = new FileOutputStream(args)) { o.write(s.toString().getBytes(StandardCharsets.UTF_8)); }
                say("args.txt: " + pr[0]);
                break;
            }
        }
        return true;
    }

    String readAsset(String name) throws Exception {
        try (InputStream in = getAssets().open(name)) {
            java.io.ByteArrayOutputStream b = new java.io.ByteArrayOutputStream();
            copy(in, b);
            return new String(b.toByteArray(), StandardCharsets.UTF_8);
        }
    }

    static void copy(InputStream in, OutputStream out) throws Exception {
        byte[] buf = new byte[65536];
        int n;
        while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
    }

    static byte[] download(String url) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
        c.setConnectTimeout(20000);
        c.setReadTimeout(60000);
        int code = c.getResponseCode();
        if (code != 200) throw new Exception("HTTP " + code + ": " + url);
        try (InputStream in = c.getInputStream()) {
            java.io.ByteArrayOutputStream b = new java.io.ByteArrayOutputStream();
            copy(in, b);
            return b.toByteArray();
        } finally {
            c.disconnect();
        }
    }

    static String sha256(File f) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-256");
        try (InputStream in = new FileInputStream(f)) {
            byte[] buf = new byte[65536];
            int n;
            while ((n = in.read(buf)) > 0) md.update(buf, 0, n);
        }
        return hex(md.digest());
    }

    static String hex(byte[] b) {
        StringBuilder s = new StringBuilder();
        for (byte x : b) s.append(String.format("%02x", x & 0xff));
        return s.toString();
    }
}
