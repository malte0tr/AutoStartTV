package de.autostarttv;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/**
 * Reacts to the device start (and to app updates) and hands the work to {@link WakeService}.
 *
 * Important: this receiver returns immediately. The start broadcast is delivered to apps
 * one after another; holding it during the start delay would hold up every other app on
 * the device that waits for it (e.g. the TV stick's own start page).
 */
public class BootReceiver extends BroadcastReceiver {

    private static final String TAG = "AutoStartTV";

    /** Several start actions may arrive; only handle the first one per start. */
    private static boolean handledThisBoot;

    @Override
    public void onReceive(Context context, Intent intent) {
        String action = intent.getAction();
        if (action == null) {
            return;
        }
        if (Intent.ACTION_MY_PACKAGE_REPLACED.equals(action)) {
            WakeService.sync(context);
            return;
        }
        synchronized (BootReceiver.class) {
            if (handledThisBoot) {
                return;
            }
            handledThisBoot = true;
        }
        Settings settings = new Settings(context);
        if (!settings.isReady()) {
            WakeService.sync(context);
            return;
        }
        if (!settings.beginBootLaunch()) {
            // The device restarted twice right after AutoStartTV opened the app:
            // skip this once so the device can start normally.
            Log.w(TAG, "Unstable starts detected, autostart skipped once");
            WakeService.sync(context);
            return;
        }
        WakeService.startForBoot(context);
    }
}
