package de.autostarttv;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;

/**
 * Opens the chosen app after the device start (after the set delay) and, if enabled,
 * whenever the screen turns on, i.e. when a TV stick wakes from standby. A start alone
 * does not cover this, because most TV sticks never shut down: "off" only means standby.
 *
 * The screen-on event can only be received by a running component, and the start delay
 * must not hold up the start broadcast, hence this (minimal) foreground service.
 */
public class WakeService extends Service {

    private static final String TAG = "AutoStartTV";
    private static final String CHANNEL = "background";
    private static final int NOTIFICATION_ID = 1;
    private static final String ACTION_BOOT = "de.autostarttv.action.BOOT";
    private static final String ACTION_TO_FRONT = "de.autostarttv.action.TO_FRONT";
    /** Ignore launches that follow each other closely. */
    private static final long MIN_INTERVAL_MS = 10_000;
    /** After this time without a new device start, the start counts as stable. */
    private static final long STABLE_AFTER_MS = 3 * 60_000;

    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable launch = this::launchApp;
    private final Runnable markStable = this::onStable;
    private long lastLaunch = -MIN_INTERVAL_MS;
    private boolean bootPending;
    private boolean stableScheduled;
    /** A launch is waiting for its delay. */
    private boolean launchScheduled;

    private final BroadcastReceiver screenReceiver = new BroadcastReceiver() {
        @Override
        public void onReceive(Context context, Intent intent) {
            if (Intent.ACTION_SCREEN_ON.equals(intent.getAction())) {
                onScreenOn();
            } else {
                // Screen went off again before the delay ran out: do not launch.
                cancelLaunch();
            }
        }
    };

    /**
     * Starts the service after the device start; it opens the app after the delay.
     * With {@code toFront}, the app was opened already and is only brought to the front.
     */
    static void startForBoot(Context context, boolean toFront) {
        Intent intent = new Intent(context, WakeService.class)
                .setAction(toFront ? ACTION_TO_FRONT : ACTION_BOOT);
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                context.startForegroundService(intent);
            } else {
                context.startService(intent);
            }
        } catch (RuntimeException e) {
            // Fallback: open the app right away without a delay.
            Log.w(TAG, "Could not start the background service", e);
            AppLauncher.launch(context, new Settings(context).getPackage());
        }
    }

    /** Starts or stops the service to match the current settings. */
    static void sync(Context context) {
        Settings settings = new Settings(context);
        Intent intent = new Intent(context, WakeService.class);
        try {
            if (settings.isReady() && settings.isWakeEnabled()) {
                if (Build.VERSION.SDK_INT >= 26) {
                    context.startForegroundService(intent);
                } else {
                    context.startService(intent);
                }
            } else {
                context.stopService(intent);
            }
        } catch (RuntimeException e) {
            // Starting from the background can be refused on some Android versions.
            Log.w(TAG, "Could not start the background service", e);
        }
    }

    @Override
    public void onCreate() {
        super.onCreate();
        try {
            startInForeground();
            IntentFilter filter = new IntentFilter(Intent.ACTION_SCREEN_ON);
            filter.addAction(Intent.ACTION_SCREEN_OFF);
            registerReceiver(screenReceiver, filter);
        } catch (RuntimeException e) {
            // Never let the background service crash the app (e.g. on unusual firmware).
            Log.w(TAG, "Background service could not start", e);
            stopSelf();
        }
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        Settings settings = new Settings(this);
        if (!settings.isReady()) {
            stopSelfIfIdle();
            return START_NOT_STICKY;
        }
        String action = intent != null ? intent.getAction() : null;
        if (ACTION_BOOT.equals(action) && !bootPending) {
            bootPending = true;
            scheduleLaunch(settings);
            scheduleStable();
        } else if (ACTION_TO_FRONT.equals(action)) {
            if (!launchScheduled) {
                // Opened already (or not planned in this process): bring it to the front now.
                // For an app that is already open this only brings its window forward.
                bootPending = true;
                openApp(settings);
                scheduleStable();
            }
            // Otherwise the launch is still waiting for its delay and comes anyway.
        }
        if (!settings.isWakeEnabled()) {
            stopSelfIfIdle();
            return START_NOT_STICKY;
        }
        return START_STICKY;
    }

    @Override
    public void onDestroy() {
        cancelLaunch();
        handler.removeCallbacks(markStable);
        try {
            unregisterReceiver(screenReceiver);
        } catch (IllegalArgumentException ignored) {
            // Was not registered.
        }
        super.onDestroy();
    }

    /** Stops the service unless it still has to finish the start launch. */
    private void stopSelfIfIdle() {
        if (!bootPending) {
            stopSelf();
        }
    }

    private void scheduleStable() {
        if (!stableScheduled) {
            stableScheduled = true;
            handler.postDelayed(markStable, STABLE_AFTER_MS);
        }
    }

    /** The device ran for a while after the start: everything is fine. */
    private void onStable() {
        bootPending = false;
        new Settings(this).endBootLaunch();
        Settings settings = new Settings(this);
        if (!settings.isReady() || !settings.isWakeEnabled()) {
            stopSelf();
        }
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    private void onScreenOn() {
        Settings settings = new Settings(this);
        if (!settings.isReady() || !settings.isWakeEnabled()) {
            return;
        }
        scheduleLaunch(settings);
    }

    private void scheduleLaunch(Settings settings) {
        handler.removeCallbacks(launch);
        handler.postDelayed(launch, settings.getDelaySeconds() * 1000L);
        launchScheduled = true;
    }

    private void cancelLaunch() {
        handler.removeCallbacks(launch);
        launchScheduled = false;
    }

    private void launchApp() {
        launchScheduled = false;
        long now = SystemClock.elapsedRealtime();
        if (now - lastLaunch < MIN_INTERVAL_MS) {
            return;
        }
        lastLaunch = now;
        openApp(new Settings(this));
    }

    private void openApp(Settings settings) {
        if (!settings.isReady()) {
            return;
        }
        String packageName = settings.getPackage();
        if (!AppLauncher.launch(this, packageName)) {
            Log.w(TAG, "Could not start " + packageName);
        }
    }

    @SuppressWarnings("deprecation")
    private void startInForeground() {
        Notification.Builder builder;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = new NotificationChannel(CHANNEL,
                    getString(R.string.notification_channel), NotificationManager.IMPORTANCE_MIN);
            channel.setShowBadge(false);
            getSystemService(NotificationManager.class).createNotificationChannel(channel);
            builder = new Notification.Builder(this, CHANNEL);
        } else {
            builder = new Notification.Builder(this).setPriority(Notification.PRIORITY_MIN);
        }
        Notification notification = builder
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(getString(R.string.app_name))
                .setContentText(getString(R.string.notification_text))
                .setOngoing(true)
                .setShowWhen(false)
                .build();
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIFICATION_ID, notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE);
        } else {
            startForeground(NOTIFICATION_ID, notification);
        }
    }
}
