package ru.naumov.fpvshkola;

import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.os.Bundle;
import android.util.Base64;
import android.view.View;
import android.view.WindowManager;
import android.webkit.WebView;
import android.widget.Toast;

import androidx.activity.OnBackPressedCallback;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;

import com.getcapacitor.BridgeActivity;

import java.nio.charset.StandardCharsets;

/**
 * Лётная школа FPV - сборка "просто игра".
 * Страницы игры лежат внутри приложения (assets/public), окно WebView открывает их без интернета.
 * Здесь только то, что нужно телефону: полный экран без системных полос, экран не гаснет,
 * кнопка "назад" возвращает на шаг назад в игре, сворачивание ставит игру и звук на паузу.
 */
public class MainActivity extends BridgeActivity {

    private long backAt = 0;

    @Override
    public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        fullScreen();

        final WebView web = getBridge().getWebView();
        web.setBackgroundColor(0xFF0A0C18);
        web.setOverScrollMode(WebView.OVER_SCROLL_NEVER);
        web.setVerticalScrollBarEnabled(false);
        web.setHorizontalScrollBarEnabled(false);
        web.getSettings().setTextZoom(100);                 // крупный шрифт телефона не ломает вёрстку игры
        web.getSettings().setMediaPlaybackRequiresUserGesture(false);
        web.getSettings().setSupportZoom(false);
        web.getSettings().setBuiltInZoomControls(false);
        web.setLongClickable(false);
        web.setHapticFeedbackEnabled(false);
        web.setOnLongClickListener(v -> true);              // долгое нажатие не выделяет текст и не зовёт меню

        // клавиатура (поле с числом в задании): окно игры поднимается над ней, поле ввода не прячется
        final View box = (View) web.getParent();
        ViewCompat.setOnApplyWindowInsetsListener(box, (v, insets) -> {
            int ime = insets.getInsets(WindowInsetsCompat.Type.ime()).bottom;
            v.setPadding(0, 0, 0, ime);
            return insets;
        });

        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override
            public void handleOnBackPressed() {
                // в игре "назад" - это шаг назад по истории страницы (закрыть окно задания, выйти из комнаты)
                if (web.canGoBack()) { web.goBack(); return; }
                long now = System.currentTimeMillis();
                if (now - backAt < 2000) { moveTaskToBack(true); return; }
                backAt = now;
                Toast.makeText(MainActivity.this, "Нажми ещё раз, чтобы свернуть игру", Toast.LENGTH_SHORT).show();
            }
        });
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        proba(intent);
    }

    /**
     * Только для ТЕСТОВОЙ сборки (debug): проверка на эмуляторе присылает шаг проверки (apk/proba-emulyator.sh),
     * например "открой этаж 1". В сборке для магазина (release) этот вход не работает.
     */
    private void proba(Intent intent) {
        if (intent == null || (getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) == 0) return;
        String b = intent.getStringExtra("proba");
        if (b == null || getBridge() == null) return;
        final String js = new String(Base64.decode(b, Base64.DEFAULT), StandardCharsets.UTF_8);
        final WebView web = getBridge().getWebView();
        web.post(() -> web.evaluateJavascript(js, null));
    }

    private void fullScreen() {
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
        WindowInsetsControllerCompat c = WindowCompat.getInsetsController(getWindow(), getWindow().getDecorView());
        c.hide(WindowInsetsCompat.Type.systemBars());
        c.setSystemBarsBehavior(WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) fullScreen();
    }

    @Override
    public void onPause() {
        super.onPause();
        WebView web = getBridge() != null ? getBridge().getWebView() : null;
        if (web != null) web.onPause();      // свернули: страница получает "скрыта", igra.js глушит голос и музыку
    }

    @Override
    public void onResume() {
        super.onResume();
        WebView web = getBridge() != null ? getBridge().getWebView() : null;
        if (web != null) web.onResume();
        fullScreen();
    }
}
