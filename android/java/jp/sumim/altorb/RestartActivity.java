package jp.sumim.altorb;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;

/* 起動し直すための小さな画面（別のプロセス ":restart" で動く）。
   altospin のプロセスが終わるのを少し待ってから AltoActivity（メニューの Set up disks ... なら SetupActivity）を開き、
   自分も終わる */
public class RestartActivity extends Activity {
    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        new Handler(Looper.getMainLooper()).postDelayed(() -> {
            boolean setup = getIntent().getBooleanExtra("setup", false);
            Intent i = new Intent(this, setup ? SetupActivity.class : AltoActivity.class);
            i.putExtra("manual", true);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
            startActivity(i);
            finish();
            System.exit(0);
        }, 700);
    }
}
