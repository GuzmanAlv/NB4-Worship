package org.nazarenobarrio4.nb4_worship

import android.app.*
import android.app.job.*
import android.content.*
import android.os.Build
import java.net.*
import java.text.SimpleDateFormat
import java.util.*
import org.json.*

private fun Context.store()=getSharedPreferences("nb4Alerts",Context.MODE_PRIVATE)
private fun alarm(c:Context,id:String)=PendingIntent.getBroadcast(c,0,
    Intent(c,Reminder::class.java).setAction(id),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

class Refresh: JobService(){
    companion object {
        fun configure(c:Context,on:Boolean){
            val jobs=c.getSystemService(JobScheduler::class.java)
            val service=ComponentName(c,Refresh::class.java)
            if(!on){
                c.store().edit().putBoolean("enabled",false).apply()
                jobs.cancel(410); jobs.cancel(411)
                c.store().all.keys.filter{it.startsWith("at:")}.forEach{c.getSystemService(AlarmManager::class.java).cancel(alarm(c,it))}
                return
            }
            val periodic = JobInfo.Builder(410,service).setPeriodic(30*60000L)
                .setPersisted(true).setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).build()
            check(jobs.schedule(periodic) == JobScheduler.RESULT_SUCCESS)
            c.store().edit().putBoolean("enabled",true).apply()
            try {
                val first = JobInfo.Builder(411,service)
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setMinimumLatency(0L).build()
                check(jobs.schedule(first) == JobScheduler.RESULT_SUCCESS)
            } catch (e: RuntimeException) {
                c.store().edit().putBoolean("enabled",false).apply()
                jobs.cancel(410)
                throw e
            }
        }
    }
    override fun onStartJob(p:JobParameters):Boolean{
        Thread {
            val retry=runCatching { sync() }.isFailure
            jobFinished(p,retry)
        }.start()
        return true
    }
    override fun onStopJob(p:JobParameters)=true
    private fun fetch(filter:String):List<JSONObject>{
        val conn=URL("https://fwwjylcjtudozrenzcdw.supabase.co/rest/v1/nb4_content?select=data&"+filter).openConnection() as HttpURLConnection
        conn.setRequestProperty("apikey","sb_publishable_K-leGvmtHHwMzcg_590-ew_hMyWT696")
        conn.connectTimeout=10000;conn.readTimeout=15000
        try{
            val arr=JSONArray(conn.inputStream.bufferedReader().use{it.readText()})
            return (0 until arr.length()).map{arr.getJSONObject(it).getJSONObject("data")}
        } finally {conn.disconnect()}
    }
    @Synchronized private fun sync(){
        val zone=TimeZone.getTimeZone("GMT-05:00")
        val fmt=SimpleDateFormat("yyyy-MM-dd HH:mm",Locale.US).apply{timeZone=zone}
        val today=fmt.format(Date()).take(10)
        val events=fetch("data-%3E%3Ekind=eq.event&data-%3E%3Edate=gte."+today)
        val songs=fetch("data-%3E%3Ekind=eq.song")
        val titles=songs.associate{it.getString("id") to it.getString("title")}
        val ids=events.map{it.getString("id")}.toSet()
        val prefs=store()
        if(!prefs.getBoolean("enabled",false))return
        val alarms=getSystemService(AlarmManager::class.java)
        val keep=mutableSetOf<String>()
        for(e in events){
            val id=e.getString("id")
            if(id.startsWith("schedule:") && id.removePrefix("schedule:") in ids)continue
            if(e.optString("status")=="Realizado"||e.optString("time").isBlank())continue
            val at=fmt.parse(e.getString("date")+" "+e.getString("time"))!!.time-7200000L
            if(at<System.currentTimeMillis()-900000L)continue
            val tag="at:"+id.removePrefix("schedule:")+":"+at
            if(prefs.getBoolean("done:"+tag,false))continue
            val items=e.optJSONArray("items")?:JSONArray()
            val body=(0 until items.length()).mapNotNull{titles[items.optString(it)]}.joinToString(" · ")
            val title=e.getString("title")+" · "+e.getString("time")
            prefs.edit().putString(tag,JSONArray(listOf(title,body)).toString()).apply()
            keep.add(tag)
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at,alarm(this,tag))
        }
        prefs.all.keys.filter{it.startsWith("at:")&&it !in keep}.forEach{
            alarms.cancel(alarm(this,it)); prefs.edit().remove(it).apply()
        }
    }
}

class Reminder: BroadcastReceiver(){
    override fun onReceive(c:Context,intent:Intent){
        val id=intent.action?:return
        val prefs=c.store()
        if(!prefs.getBoolean("enabled",false)||prefs.getBoolean("done:"+id,false))return
        val data=JSONArray(prefs.getString(id,null)?:return)
        if (show(c,id,data.getString(0),data.getString(1))) {
            prefs.edit().putBoolean("done:"+id,true).remove(id).apply()
        }
    }

    fun show(c:Context,id:String,title:String,message:String):Boolean {
        val manager=c.getSystemService(NotificationManager::class.java)
        if(!manager.areNotificationsEnabled())return false
        val channel="ministerio"
        val builder=if(Build.VERSION.SDK_INT>=26){
            manager.createNotificationChannel(NotificationChannel(channel,"Ensayos y cultos",NotificationManager.IMPORTANCE_HIGH).apply{enableVibration(true)})
            if(manager.getNotificationChannel(channel)?.importance==NotificationManager.IMPORTANCE_NONE)return false
            Notification.Builder(c,channel)
        }else Notification.Builder(c).setDefaults(Notification.DEFAULT_ALL)
        val body=message.ifEmpty{"NB4 Worship"}
        val open=PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
        manager.notify(id,id.hashCode(),builder.setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title).setContentText(body).setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(open).setAutoCancel(true).build())
        return true
    }
}
