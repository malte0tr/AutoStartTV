package de.autostarttv;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.util.Log;

/**
 * Reacts to the device start (and to app updates) and hands the work to {@link WakeService}.
 *
 * Two start messages are used:
 * <ul>
 *   <li>The early one ({@code LOCKED_BOOT_COMPLETED}) only goes to a few apps and
 *       therefore arrives much sooner. The app is opened after it.</li>
 *   <li>The normal one ({@code BOOT_COMPLETED}) goes to all apps one after another and can
 *       take a long time. When it arrives, the app is brought to the front once more, in
 *       case the TV stick's own start page has covered it in the meantime.</li>
 * </ul>
 *
 * This receiver returns immediately: holding a start message would hold up every
 * other app on the device that waits for it.
 */
public class BootReceiver extends BroadcastReceiver {

    private static final String TAG = "AutoStartTV";

    /** For Android versions without a boot counter: handle one start per process. */
    private static boolean handledThisProcess;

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
        Settings settings = new Settings(context);
        if (!settings.isReady()) {
            WakeService.sync(context);
            return;
        }
        if (!isFirstMessageThisBoot(context, settings)) {
            // The early message was handled already: just make sure the app is in front.
            if (!Intent.ACTION_LOCKED_BOOT_COMPLETED.equals(action)) {
                WakeService.startForBoot(context, true);
            }
            return;
        }
        if (!settings.beginBootLaunch()) {
            // The device restarted twice right after AutoStartTV opened the app:
            // skip this once so the device can start normally.
            Log.w(TAG, "Unstable starts detected, autostart skipped once");
            WakeService.sync(context);
            return;
        }
        WakeService.startForBoot(context, false);
    }

    private static boolean isFirstMessageThisBoot(Context context, Settings settings) {
        if (Build.VERSION.SDK_INT >= 24) {
            int bootCount = android.provider.Settings.Global.getInt(
                    context.getContentResolver(), android.provider.Settings.Global.BOOT_COUNT, -1);
            if (bootCount >= 0) {
                return settings.markBootHandled(bootCount);
            }
        }
        synchronized (BootReceiver.class) {
            if (handledThisProcess) {
                return false;
            }
            handledThisProcess = true;
            return true;
        }
    }
}
