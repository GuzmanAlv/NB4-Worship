package org.nazarenobarrio4.nb4_worship
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.os.Build
import android.content.pm.PackageManager
import android.Manifest

class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "nb4/reminders").setMethodCallHandler { call, result ->
            val enable = call.arguments == true
            if(enable && Build.VERSION.SDK_INT>=33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED){
                if(waiting!=null) result.success("Permiso pendiente") else {
                    waiting=result
                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS),501)
                }
            } else {
                Refresh.configure(applicationContext,enable)
                result.success("ok")
            }
        }
    }
    override fun onRequestPermissionsResult(code:Int,names:Array<out String>,results:IntArray) {
        super.onRequestPermissionsResult(code,names,results)
        if(code==501){
            val allow=results.firstOrNull()==PackageManager.PERMISSION_GRANTED
            if(allow)Refresh.configure(applicationContext,true)
            waiting?.success(if(allow)"ok" else "Activa las notificaciones en Ajustes.")
            waiting=null
        }
    }
}