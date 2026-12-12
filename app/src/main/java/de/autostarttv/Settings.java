package de.autostarttv;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;
import android.os.UserManager;

/** Small wrapper around the stored settings. */
final class Settings {

    static final int[] DELAYS = {0, 2, 5, 10, 20, 30};

    private static final String FILE = "settings";
    private static final String KEY_ENABLED = "enabled";
    private static final String KEY_PACKAGE = "package";
    private static final String KEY_DELAY = "delay";
    private static final String KEY_WAKE = "wake";
    private static final String KEY_BOOT_PENDING = "boot_pending";
    private static final String KEY_UNSTABLE = "unstable_boots";
    private static final String KEY_HANDLED_BOOT = "handled_boot";
    private static final String KEY_MIGRATED = "migrated";
    /** After this many quick restarts in a row, the autostart is skipped once. */
    private static final int MAX_UNSTABLE = 2;

    private final Context context;
    private final SharedPreferences prefs;

    Settings(Context context) {
        this.context = context.getApplicationContext();
        prefs = storage(this.context).getSharedPreferences(FILE, Context.MODE_PRIVATE);
    }

    /**
     * Settings live in device-protected storage, so they can be read at the very
     * beginning of the device start (before the early start message is answered).
     * Older versions stored them in normal storage; they are moved over once.
     */
    private static Context storage(Context context) {
        if (Build.VERSION.SDK_INT < 24) {
            return context;
        }
        Context deviceContext = context.createDeviceProtectedStorageContext();
        SharedPreferences prefs = deviceContext.getSharedPreferences(FILE, Context.MODE_PRIVATE);
        if (!prefs.getBoolean(KEY_MIGRATED, false)) {
            UserManager userManager = context.getSystemService(UserManager.class);
            if (userManager != null && userManager.isUserUnlocked()) {
                deviceContext.moveSharedPreferencesFrom(context, FILE);
                deviceContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)
                        .edit().putBoolean(KEY_MIGRATED, true).apply();
            }
        }
        return deviceContext;
    }

    /**
     * Marks the current device start as handled. Returns false if it was handled
     * already (the early and the normal start message both arrive).
     */
    @android.annotation.SuppressLint("ApplySharedPref") // must be saved right away
    boolean markBootHandled(int bootCount) {
        if (bootCount < 0) {
            return true; // Unknown on old Android versions; the receiver checks itself.
        }
        if (prefs.getInt(KEY_HANDLED_BOOT, -1) == bootCount) {
            return false;
        }
        prefs.edit().putInt(KEY_HANDLED_BOOT, bootCount).commit();
        return true;
    }

    /**
     * Also open the app when the device wakes from standby. On by default on TVs
     * (TV sticks usually go to standby instead of shutting down), off on phones.
     */
    boolean isWakeEnabled() {
        return prefs.getBoolean(KEY_WAKE, isTv());
    }

    void setWakeEnabled(boolean enabled) {
        prefs.edit().putBoolean(KEY_WAKE, enabled).apply();
    }

    /** True when autostart is on and an app is chosen. */
    boolean isReady() {
        return isEnabled() && getPackage() != null;
    }

    /**
     * Called at device start. Returns false if the device restarted twice in a row
     * shortly after AutoStartTV opened the app; then the launch is skipped once,
     * so a problem with the chosen app can never keep the device from starting.
     */
    @android.annotation.SuppressLint("ApplySharedPref") // must be saved before a possible crash
    boolean beginBootLaunch() {
        int unstable = prefs.getBoolean(KEY_BOOT_PENDING, false)
                ? prefs.getInt(KEY_UNSTABLE, 0) + 1 : 0;
        boolean launch = unstable < MAX_UNSTABLE;
        prefs.edit()
                .putInt(KEY_UNSTABLE, launch ? unstable : 0)
                .putBoolean(KEY_BOOT_PENDING, launch)
                .commit();
        return launch;
    }

    /** The device has been running stably since the start. */
    void endBootLaunch() {
        prefs.edit().putBoolean(KEY_BOOT_PENDING, false).putInt(KEY_UNSTABLE, 0).apply();
    }

    private boolean isTv() {
        android.content.pm.PackageManager pm = context.getPackageManager();
        return pm.hasSystemFeature("android.software.leanback")
                || pm.hasSystemFeature("amazon.hardware.fire_tv");
    }

    boolean isEnabled() {
        return prefs.getBoolean(KEY_ENABLED, false);
    }

    void setEnabled(boolean enabled) {
        prefs.edit().putBoolean(KEY_ENABLED, enabled).apply();
    }

    String getPackage() {
        return prefs.getString(KEY_PACKAGE, null);
    }

    void setPackage(String packageName) {
        prefs.edit().putString(KEY_PACKAGE, packageName).apply();
    }

    int getDelaySeconds() {
        return prefs.getInt(KEY_DELAY, 5);
    }

    void setDelaySeconds(int seconds) {
        prefs.edit().putInt(KEY_DELAY, seconds).apply();
    }
}
