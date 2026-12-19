package com.retro.mymusic.my_music

import android.app.*
import android.content.*
import android.os.*
import androidx.core.app.NotificationCompat
import io.flutter.plugin.common.MethodChannel
import java.io.File

private const val CHANNEL = "library_transfer"
private const val ID = 4182
private fun notice(context: Context): NotificationCompat.Builder {
    if (Build.VERSION.SDK_INT >= 26) {
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(CHANNEL,"Backup & transfer",NotificationManager.IMPORTANCE_LOW))
    }
    val open = PendingIntent.getActivity(context, ID, Intent(context, MainActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),PendingIntent.FLAG_IMMUTABLE)
    return NotificationCompat.Builder(context,CHANNEL).setSmallIcon(R.drawable.ic_notification)
        .setContentIntent(open).setOnlyAlertOnce(true).setContentTitle("MyMusic · Backup & transfer")
}

class BackupReminder : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val p=context.getSharedPreferences(CHANNEL,0)
        val days=p.getInt("days",0)
        if(days>0)p.edit().putLong("next",System.currentTimeMillis()+days*AlarmManager.INTERVAL_DAY).apply()
        if(p.getBoolean("dirty",false) && p.getInt("days",0)>0) {
            val notification=notice(context).setContentText("Your library has changed. Open Settings to update your backup.")
                .setAutoCancel(true).build()
            runCatching { context.getSystemService(NotificationManager::class.java).notify(ID+1,notification) }
        }
    }
}

class LibraryTransferService : Service() {
    companion object {
        private var instance: LibraryTransferService? = null
        private var channel: MethodChannel? = null
        fun bind(activity: MainActivity, bridge: MethodChannel) {
            channel=bridge
            bridge.setMethodCallHandler { call,result ->
                try {
                    val intent=Intent(activity,LibraryTransferService::class.java)
                    when(call.method){
                        "start" -> {
                            if(Build.VERSION.SDK_INT>=26) activity.startForegroundService(intent) else activity.startService(intent)
                            result.success(null)
                        }
                        "stop" -> { activity.stopService(intent);result.success(null) }
                        "status" -> {
                            instance?.update(call.argument<String>("text")!!,call.argument<Int>("percent")!!,call.argument<Boolean>("paused")!!)
                            val power=activity.getSystemService(PowerManager::class.java)
                            val battery=activity.getSystemService(BatteryManager::class.java)
                            result.success(mapOf("hot" to (Build.VERSION.SDK_INT>=29 && power.currentThermalStatus>=PowerManager.THERMAL_STATUS_SEVERE),
                                "charging" to battery.isCharging, "battery" to battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)))
                        }
                        "space" -> {
                            val dir=File(call.arguments as String)
                            result.success(mapOf("free" to dir.usableSpace, "volume" to android.system.Os.stat(dir.path).st_dev,
                                "write" to (dir.isDirectory && dir.canWrite())))
                        }
                        "network" -> activity.requestLocalNetwork(result)
                        "reminder" -> {
                            val days=call.arguments as Int
                            val prefs=activity.getSharedPreferences(CHANNEL,0)
                            val alarm=activity.getSystemService(AlarmManager::class.java)
                            val pi=PendingIntent.getBroadcast(activity,ID,Intent(activity,BackupReminder::class.java),PendingIntent.FLAG_IMMUTABLE)
                            alarm.cancel(pi)
                            val period=days*AlarmManager.INTERVAL_DAY
                            val now=System.currentTimeMillis()
                            val next=if(prefs.getInt("days",0)==days) prefs.getLong("next",now+period) else now+period
                            prefs.edit().putInt("days",days).putLong("next",next).apply()
                            if(days>0) alarm.setInexactRepeating(AlarmManager.RTC,next,period,pi)
                            result.success(null)
                        }
                        "dirty" -> {
                            activity.getSharedPreferences(CHANNEL,0).edit().putBoolean("dirty",call.arguments as Boolean).apply()
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch(e:Exception){result.error("transfer",e.message,null)}
            }
        }
    }

    private var wake: PowerManager.WakeLock? = null
    override fun onBind(intent: Intent?) = null
    override fun onStartCommand(intent: Intent?,flags:Int,startId:Int):Int {
        instance=this
        if(intent?.action=="pause") channel?.invokeMethod("toggle",null)
        else {
            startForeground(ID,notice(this).setContentText("Preparing library").setOngoing(true).build())
            wake=getSystemService(PowerManager::class.java).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK,"MyMusic:Transfer")
            wake?.acquire(600000L)
        }
        return START_NOT_STICKY
    }
    private fun update(text:String,percent:Int,paused:Boolean){
        if(paused && wake?.isHeld==true)wake?.release()
        if(!paused && wake?.isHeld==false)wake?.acquire(600000L)
        val toggle=PendingIntent.getService(this,ID,Intent(this,LibraryTransferService::class.java).setAction("pause"),PendingIntent.FLAG_IMMUTABLE)
        val note=notice(this).setContentText(text).setOngoing(true).setProgress(100,percent,percent<0)
            .addAction(0,if(paused)"Resume" else "Pause",toggle).build()
        getSystemService(NotificationManager::class.java).notify(ID,note)
    }
    override fun onTimeout(startId:Int, fgsType:Int){
        channel?.invokeMethod("timeout",null)
        stopSelf()
    }
    override fun onDestroy(){
        if(wake?.isHeld==true)wake?.release()
        instance=null
        super.onDestroy()
    }
}
