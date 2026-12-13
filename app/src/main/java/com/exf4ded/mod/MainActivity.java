package com.android.support;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.AsyncTask;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.util.DisplayMetrics;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

public class MainActivity extends Activity {

    private static final String LIB_URL =
        "https://panel.ghossthub.com/library/libHELLKNOWN.so";
    private static final String LIB_NAME = "libHELLKNOWN.so";
    private static final String GAME_ACTIVITY = "com.tencent.tmgp.cod.CODMainActivity";

    private TextView statusLabel;
    private TextView progressLabel;
    private FrameLayout progressTrack;
    private View progressFill;
    private Button launchBtn;
    private boolean isLaunching = false;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        requestWindowFeature(Window.FEATURE_NO_TITLE);
        getWindow().setFlags(
            WindowManager.LayoutParams.FLAG_FULLSCREEN,
            WindowManager.LayoutParams.FLAG_FULLSCREEN
        );
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            getWindow().setStatusBarColor(Color.parseColor("#100B1A"));
            getWindow().setNavigationBarColor(Color.parseColor("#100B1A"));
        }

        buildUi();
        checkOverlayPermission();
    }

    private int dp(int value) {
        return (int) TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP, value, getResources().getDisplayMetrics()
        );
    }

    private GradientDrawable roundedBox(int fillColor, int strokeColor, int strokeDp, int radiusDp) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(fillColor);
        d.setCornerRadius(dp(radiusDp));
        if (strokeDp > 0) {
            d.setStroke(dp(strokeDp), strokeColor);
        }
        return d;
    }

    private LinearLayout.LayoutParams centeredWrap(int topDp, int bottomDp) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        );
        lp.gravity = Gravity.CENTER_HORIZONTAL;
        lp.topMargin = dp(topDp);
        lp.bottomMargin = dp(bottomDp);
        return lp;
    }

    private void buildUi() {
        DisplayMetrics dm = getResources().getDisplayMetrics();
        int cardW = Math.min(dp(330), (int) (dm.widthPixels * 0.88f));

        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.setVerticalScrollBarEnabled(false);
        GradientDrawable bgGrad = new GradientDrawable(
            GradientDrawable.Orientation.TL_BR,
            new int[]{ Color.parseColor("#1A102B"), Color.parseColor("#100B1A"), Color.parseColor("#160E24") }
        );
        scroll.setBackground(bgGrad);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setPadding(dp(16), dp(24), dp(16), dp(24));

        // Centered Responsive Melora Card
        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.VERTICAL);
        card.setGravity(Gravity.CENTER_HORIZONTAL);
        card.setPadding(dp(24), dp(28), dp(24), dp(24));
        card.setBackground(roundedBox(
            Color.parseColor("#EA181320"),
            Color.parseColor("#55A855F7"),
            1,
            22
        ));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
            cardW, LinearLayout.LayoutParams.WRAP_CONTENT
        );
        cardLp.gravity = Gravity.CENTER;
        card.setLayoutParams(cardLp);

        // Brand Emblem ("H")
        TextView emblem = new TextView(this);
        emblem.setText("H");
        emblem.setTextColor(Color.parseColor("#F6F2FF"));
        emblem.setTextSize(TypedValue.COMPLEX_UNIT_SP, 26);
        emblem.setTypeface(Typeface.DEFAULT_BOLD);
        emblem.setGravity(Gravity.CENTER);
        emblem.setBackground(roundedBox(
            Color.parseColor("#33A855F7"),
            Color.parseColor("#AAA855F7"),
            1,
            16
        ));
        LinearLayout.LayoutParams embLp = new LinearLayout.LayoutParams(dp(58), dp(58));
        embLp.gravity = Gravity.CENTER_HORIZONTAL;
        embLp.bottomMargin = dp(14);
        emblem.setLayoutParams(embLp);
        card.addView(emblem);

        // Title
        TextView title = new TextView(this);
        title.setText("HELLKNOWN");
        title.setGravity(Gravity.CENTER);
        title.setTextColor(Color.parseColor("#F6F2FF"));
        title.setTextSize(TypedValue.COMPLEX_UNIT_SP, 20);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            title.setLetterSpacing(0.14f);
        }
        title.setLayoutParams(centeredWrap(0, 0));
        card.addView(title);

        // Version Pill Badge
        TextView badge = new TextView(this);
        badge.setText("CODM 1.6.57  ·  MELORA V4");
        badge.setGravity(Gravity.CENTER);
        badge.setTextColor(Color.parseColor("#D8B4FE"));
        badge.setTextSize(TypedValue.COMPLEX_UNIT_SP, 10);
        badge.setTypeface(Typeface.DEFAULT_BOLD);
        badge.setPadding(dp(12), dp(5), dp(12), dp(5));
        badge.setBackground(roundedBox(
            Color.parseColor("#26A855F7"),
            Color.parseColor("#66C084FC"),
            1,
            50
        ));
        badge.setLayoutParams(centeredWrap(8, 22));
        card.addView(badge);

        // Status text
        statusLabel = new TextView(this);
        statusLabel.setText("● Ready to launch");
        statusLabel.setGravity(Gravity.CENTER);
        statusLabel.setTextColor(Color.parseColor("#34D399"));
        statusLabel.setTextSize(TypedValue.COMPLEX_UNIT_SP, 12);
        statusLabel.setLayoutParams(centeredWrap(0, 12));
        card.addView(statusLabel);

        // Custom Melora Progress Track (hidden until download starts)
        progressTrack = new FrameLayout(this);
        progressTrack.setBackground(roundedBox(Color.parseColor("#22FFFFFF"), 0, 0, 50));
        progressTrack.setVisibility(View.GONE);
        LinearLayout.LayoutParams ptLp = new LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, dp(7)
        );
        ptLp.bottomMargin = dp(8);
        progressTrack.setLayoutParams(ptLp);

        progressFill = new View(this);
        progressFill.setBackground(roundedBox(Color.parseColor("#A855F7"), 0, 0, 50));
        progressFill.setLayoutParams(new FrameLayout.LayoutParams(0, FrameLayout.LayoutParams.MATCH_PARENT));
        progressTrack.addView(progressFill);
        card.addView(progressTrack);

        progressLabel = new TextView(this);
        progressLabel.setText("");
        progressLabel.setGravity(Gravity.CENTER);
        progressLabel.setTextColor(Color.parseColor("#988EA8"));
        progressLabel.setTextSize(TypedValue.COMPLEX_UNIT_SP, 11);
        progressLabel.setVisibility(View.GONE);
        progressLabel.setLayoutParams(centeredWrap(0, 14));
        card.addView(progressLabel);

        // Primary Glowing Violet Launch Button
        launchBtn = new Button(this);
        launchBtn.setText("LAUNCH HELLKNOWN");
        launchBtn.setAllCaps(false);
        launchBtn.setGravity(Gravity.CENTER);
        launchBtn.setPadding(dp(12), 0, dp(12), 0);
        launchBtn.setTextColor(Color.WHITE);
        launchBtn.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13);
        launchBtn.setTypeface(Typeface.DEFAULT_BOLD);
        launchBtn.setBackground(roundedBox(
            Color.parseColor("#A855F7"),
            Color.parseColor("#C084FC"),
            1,
            12
        ));
        LinearLayout.LayoutParams btnLp = new LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, dp(44)
        );
        btnLp.gravity = Gravity.CENTER_HORIZONTAL;
        launchBtn.setLayoutParams(btnLp);
        launchBtn.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                if (!isLaunching) {
                    startDownloadAndLaunch();
                }
            }
        });
        card.addView(launchBtn);

        // Footer
        TextView footer = new TextView(this);
        footer.setText("@hellknown  ·  Direct Loader");
        footer.setGravity(Gravity.CENTER);
        footer.setTextColor(Color.parseColor("#7D748D"));
        footer.setTextSize(TypedValue.COMPLEX_UNIT_SP, 11);
        footer.setLayoutParams(centeredWrap(18, 0));
        card.addView(footer);

        root.addView(card);
        scroll.addView(root);
        setContentView(scroll);
    }

    private void setProgressPct(int pct) {
        int clamped = Math.max(0, Math.min(100, pct));
        int trackW = progressTrack.getWidth();
        if (trackW > 0) {
            FrameLayout.LayoutParams lp = (FrameLayout.LayoutParams) progressFill.getLayoutParams();
            lp.width = (int) (trackW * (clamped / 100.0f));
            progressFill.setLayoutParams(lp);
        }
    }

    private void checkOverlayPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            Toast.makeText(this, "Please grant Overlay permission for HELLKNOWN", Toast.LENGTH_LONG).show();
            try {
                Intent intent = new Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:" + getPackageName())
                );
                startActivity(intent);
            } catch (Throwable ignored) {
            }
        }
    }

    private void startDownloadAndLaunch() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            checkOverlayPermission();
            return;
        }
        isLaunching = true;
        launchBtn.setEnabled(false);
        launchBtn.setText("LOADING...");
        statusLabel.setText("● Downloading libhellknown.so...");
        statusLabel.setTextColor(Color.parseColor("#C084FC"));
        progressTrack.setVisibility(View.VISIBLE);
        setProgressPct(0);
        progressLabel.setVisibility(View.VISIBLE);
        progressLabel.setText("Connecting...");

        new DownloadAndInjectTask().execute();
    }

    private class DownloadAndInjectTask extends AsyncTask<Void, Integer, File> {
        private String errorMsg = null;

        @Override
        protected File doInBackground(Void... params) {
            File target = new File(getFilesDir(), LIB_NAME);
            File temp = new File(getFilesDir(), LIB_NAME + ".tmp");
            if (target.exists()) target.delete();
            if (temp.exists()) temp.delete();

            HttpURLConnection conn = null;
            InputStream in = null;
            FileOutputStream out = null;
            try {
                URL url = new URL(LIB_URL);
                conn = (HttpURLConnection) url.openConnection();
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(30000);
                conn.setRequestProperty("User-Agent", "HELLKNOWN-Loader/4.0");
                conn.connect();

                int code = conn.getResponseCode();
                if (code != HttpURLConnection.HTTP_OK) {
                    errorMsg = "Server error: HTTP " + code;
                    return null;
                }

                int total = conn.getContentLength();
                in = conn.getInputStream();
                out = new FileOutputStream(temp);

                byte[] buf = new byte[16384];
                long downloaded = 0;
                int read;
                while ((read = in.read(buf)) != -1) {
                    out.write(buf, 0, read);
                    downloaded += read;
                    if (total > 0) {
                        publishProgress((int) ((downloaded * 100L) / total), (int) (downloaded / 1024));
                    } else {
                        publishProgress(50, (int) (downloaded / 1024));
                    }
                }
                out.flush();
                out.close();
                out = null;
                in.close();
                in = null;

                if (!temp.renameTo(target)) {
                    errorMsg = "Failed to save library";
                    return null;
                }
                target.setReadable(true, false);
                target.setExecutable(true, false);
                return target;
            } catch (Throwable t) {
                errorMsg = t.getMessage() != null ? t.getMessage() : "Download failed";
                return null;
            } finally {
                try { if (out != null) out.close(); } catch (Throwable ignored) {}
                try { if (in != null) in.close(); } catch (Throwable ignored) {}
                if (conn != null) conn.disconnect();
            }
        }

        @Override
        protected void onProgressUpdate(Integer... values) {
            int pct = values[0];
            int kb = values[1];
            setProgressPct(pct);
            progressLabel.setText(pct + "%  ·  " + kb + " KB");
        }

        @Override
        protected void onPostExecute(File libFile) {
            if (libFile == null || !libFile.exists()) {
                isLaunching = false;
                launchBtn.setEnabled(true);
                launchBtn.setText("RETRY LAUNCH");
                statusLabel.setText("● " + (errorMsg != null ? errorMsg : "Download failed"));
                statusLabel.setTextColor(Color.parseColor("#FB7185"));
                return;
            }

            try {
                setProgressPct(100);
                statusLabel.setText("● Injecting HELLKNOWN...");
                statusLabel.setTextColor(Color.parseColor("#34D399"));
                System.load(libFile.getAbsolutePath());

                startActivity(new Intent(MainActivity.this, Class.forName(GAME_ACTIVITY)));
                finish();
            } catch (Throwable t) {
                isLaunching = false;
                launchBtn.setEnabled(true);
                launchBtn.setText("RETRY LAUNCH");
                statusLabel.setText("● Launch error: " + t.getMessage());
                statusLabel.setTextColor(Color.parseColor("#FB7185"));
            }
        }
    }
}
