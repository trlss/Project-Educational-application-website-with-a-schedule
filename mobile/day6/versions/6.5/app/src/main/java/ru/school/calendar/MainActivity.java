package ru.school.calendar;

import androidx.activity.ComponentActivity;
import androidx.activity.OnBackPressedCallback;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.print.PrintManager;
import android.util.Base64;
import android.webkit.*;
import android.widget.Toast;
import org.json.JSONObject;
import java.io.OutputStream;

public class MainActivity extends ComponentActivity {
    private WebView view;
    private CampusWindows campusWindows;
    @Override protected void onDestroy(){
        if(campusWindows!=null)campusWindows.close();
        super.onDestroy();
    }
    private static CollegeApi server;
    private static synchronized void startServer(){
        if(server != null) return;
        try {
            CollegeApi instance = new CollegeApi();
            instance.start(5000,true);
            server = instance;
        } catch (Exception e) { android.util.Log.e("CollegeAPI", "Ошибка запуска", e); }
    }
    private byte[] pending;
    private ValueCallback<Uri[]> chooser;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        startServer();
        getWindow().setDecorFitsSystemWindows(false);
        getWindow().setStatusBarColor(android.graphics.Color.TRANSPARENT);
        getWindow().setNavigationBarColor(android.graphics.Color.TRANSPARENT);
        android.widget.FrameLayout safeArea = new android.widget.FrameLayout(this);
        safeArea.setBackgroundColor(0xfff4f9fc);
        view = new WebView(this);
        safeArea.addView(view, new android.widget.FrameLayout.LayoutParams(-1, -1));
        // Keep the entire WebView, including fixed navigation, inside the system bars.
        safeArea.setOnApplyWindowInsetsListener((v, w) -> {
            android.graphics.Insets bars = w.getInsetsIgnoringVisibility(
                    android.view.WindowInsets.Type.systemBars()
                    | android.view.WindowInsets.Type.displayCutout());
            android.graphics.Insets ime = w.getInsets(android.view.WindowInsets.Type.ime());
            v.setPadding(bars.left, Math.max(bars.top, Math.round(48 * getResources().getDisplayMetrics().density)), bars.right, Math.max(bars.bottom, ime.bottom));
            return android.view.WindowInsets.CONSUMED;
        });
        setContentView(safeArea);
        android.view.WindowInsetsController controller = getWindow().getInsetsController();
        int lightBars = android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                | android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
        if (controller != null) controller.setSystemBarsAppearance(lightBars, lightBars);
        safeArea.requestApplyInsets();
        // Inter sizes follow the mobile frames. Keep explicit accessibility sizes available.
        int zoom = view.getSettings().getTextZoom();
        if (zoom > 100 && zoom <= 115) view.getSettings().setTextZoom(100);
        view.getSettings().setJavaScriptEnabled(true);
        view.getSettings().setDomStorageEnabled(true);
        view.getSettings().setAllowFileAccess(false);
        view.setWebViewClient(new WebViewClient(){
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest request){
                return true;
            }
        });
        view.setWebChromeClient(new WebChromeClient(){
            @Override public boolean onJsConfirm(WebView v, String url, String message, JsResult result){
                if (!url.startsWith("file:///android_asset/")) return false;
                new android.app.AlertDialog.Builder(MainActivity.this)
                    .setTitle("jornal_sw")
                    .setMessage(message)
                    .setNegativeButton("Нет", (dialog, which) -> result.cancel())
                    .setPositiveButton("Да", (dialog, which) -> result.confirm())
                    .setOnCancelListener(dialog -> result.cancel())
                    .show();
                return true;
            }
            @Override public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p){
                if(chooser!=null) chooser.onReceiveValue(null);
                chooser=cb;
                startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*")
                        .addCategory(Intent.CATEGORY_OPENABLE),2);
                return true;
            }
        });
        view.addJavascriptInterface(new Bridge(),"College");
        if (!BuildConfig.CAMPUS_ORIGIN.isEmpty()) {
            campusWindows=new CampusWindows(view);
            view.addJavascriptInterface(campusWindows,"CampusWindows");
        }
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override public void handleOnBackPressed() {
                reply("back()");
            }
        });
        view.loadUrl("file:///android_asset/mobile.html");
    }

    // Extend the mobile frame paint behind Android system icons without moving touch targets.
    private static final class BarBackground extends android.graphics.drawable.Drawable {
        private final int scene;
        private final float dp;
        BarBackground(int scene,float dp){this.scene=scene;this.dp=dp;}
        @Override public void draw(android.graphics.Canvas canvas){
            android.graphics.Rect bounds=getBounds();
            float w=bounds.width(),h=bounds.height();
            boolean sky=scene==2||scene==5,full=scene==3||scene==4;
            float height=full?h:dp*(scene==1?470:scene==2?310:scene==5?336:scene==6?270:220);
            float ax=(sky?.50f:.87f)/w,ay=(sky?.87f:.50f)/height;
            float norm=ax*ax+ay*ay,offset=sky?.18f:.35f;
            android.graphics.Paint paint=new android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG);
            paint.setShader(new android.graphics.LinearGradient(ax*offset/norm,ay*offset/norm,
                ax*(offset+1)/norm,ay*(offset+1)/norm,sky?0xff22a8e8:0xff0c74bc,
                sky?0xff0b5a9e:0xff0a3f6e,android.graphics.Shader.TileMode.CLAMP));
            canvas.drawColor(0xffffffff);
            canvas.drawRect(0,0,w,Math.min(height,h),paint);
            paint.setShader(null);
            paint.setColor(sky?0x1affffff:full?0x0fffffff:0x12ffffff);
            float x=scene==6?10:scene==2?30:scene==1||scene==4?25:20;
            float y=scene==6||scene==7?50:scene==1||scene==4?55:60;
            float r=scene==3?180:scene==1||scene==4?165:140;
            canvas.drawCircle(w-x*dp,y*dp,r*dp,paint);
            if(full){
                paint.setColor(0x0dffffff);
                canvas.drawCircle((scene==3?40:30)*dp,h-(scene==3?100:150)*dp,(scene==3?160:150)*dp,paint);
            }
        }
        @Override public void setAlpha(int alpha){}
        @Override public void setColorFilter(android.graphics.ColorFilter filter){}
        @Override public int getOpacity(){return android.graphics.PixelFormat.OPAQUE;}
    }

    @Override public void onRequestPermissionsResult(int code,String[] permissions,int[] results){
        super.onRequestPermissionsResult(code,permissions,results);
        if(code==65&&campusWindows!=null)campusWindows.alerts(results.length>0&&results[0]==0);
    }
    public class Bridge {
        @JavascriptInterface public void printSchedule(String html){
            runOnUiThread(()->{
                WebView paper=new WebView(MainActivity.this);
                paper.getSettings().setBlockNetworkLoads(true);
                paper.getSettings().setAllowFileAccess(false);
                paper.getSettings().setAllowContentAccess(false);
                paper.setWebViewClient(new WebViewClient(){
                    @Override public void onPageFinished(WebView w,String url){
                        getSystemService(PrintManager.class).print("Расписание",w.createPrintDocumentAdapter("Расписание"),null);
                    }
                });
                paper.loadDataWithBaseURL(null,html,"text/html","UTF-8",null);
            });
        }
        @JavascriptInterface public void barTheme(int mode){
            runOnUiThread(() -> {
                android.view.View parent=(android.view.View)view.getParent();
                if(mode==0)parent.setBackgroundColor(0xffffffff);
                else parent.setBackground(new BarBackground(mode,getResources().getDisplayMetrics().density));
                int a=android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS;
                int b=android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
                android.view.WindowInsetsController c=getWindow().getInsetsController();
                if(c!=null)c.setSystemBarsAppearance(mode==0?a|b:(mode==3||mode==4)?0:b,a|b);
            });
        }
        @JavascriptInterface public void meeting(String url){
            Uri uri=Uri.parse(url);
            if(!"https".equals(uri.getScheme()) || uri.getHost()==null)return;
            runOnUiThread(() -> {
                try {startActivity(new Intent(Intent.ACTION_VIEW,uri));}
                catch(android.content.ActivityNotFoundException e){Toast.makeText(MainActivity.this,"Нет приложения для открытия ссылки",Toast.LENGTH_SHORT).show();}
            });
        }
        @JavascriptInterface public void requestCollege(String json) {
            new Thread(() -> {
                java.net.HttpURLConnection conn = null;
                try {
                    if(server == null) throw new java.io.IOException("Сервер колледжа не запущен");
                    String url="http://127.0.0.1:"+CollegeApi.PORT+"/api/college";
                    android.util.Log.i("CollegeAPI","POST "+url);
                    conn=(java.net.HttpURLConnection)new java.net.URL(url).openConnection(java.net.Proxy.NO_PROXY);
                    conn.setInstanceFollowRedirects(false);
                    conn.setRequestMethod("POST");
                    conn.setConnectTimeout(4000);
                    conn.setReadTimeout(8000);
                    conn.setDoOutput(true);
                    conn.setRequestProperty("Content-Type","application/json; charset=utf-8");
                    byte[] body=json.getBytes(java.nio.charset.StandardCharsets.UTF_8);
                    conn.setFixedLengthStreamingMode(body.length);
                    try(OutputStream out=conn.getOutputStream()){out.write(body);}
                    int status=conn.getResponseCode();
                    android.util.Log.i("CollegeAPI","HTTP "+status);
                    if(status!=200)throw new java.io.IOException("HTTP "+status);
                    try(java.io.BufferedReader input=new java.io.BufferedReader(
                            new java.io.InputStreamReader(conn.getInputStream(),"UTF-8"))){
                        StringBuilder text=new StringBuilder();
                        String line;
                        while((line=input.readLine())!=null)text.append(line);
                        reply("received(0,"+new JSONObject(text.toString()).toString()+")");
                    }
                } catch(Exception e) {
                    reply("received(0,null,"+JSONObject.quote(e.toString())+")");
                } finally {
                    if(conn!=null)conn.disconnect();
                }
            }).start();
        }

        @JavascriptInterface public void holidays(int year){
            new Thread(() -> {
                try {
                    String data = HolidayApi.fetch(year);
                    reply("received("+year+","+data+")");
                } catch(Exception e){
                    reply("received("+year+",null,"+JSONObject.quote(e.toString())+")");
                }
            }).start();
        }
        @JavascriptInterface public void save(String name,String mime,String bytes){
            pending=Base64.decode(bytes,Base64.DEFAULT);
            runOnUiThread(() -> startActivityForResult(new Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .setType(mime).putExtra(Intent.EXTRA_TITLE,name),1));
        }
        @JavascriptInterface public void print(){
            runOnUiThread(() -> getSystemService(PrintManager.class).print("Расписание",
                    view.createPrintDocumentAdapter("Расписание"),null));
        }
    }
    private void reply(String js){runOnUiThread(() -> view.evaluateJavascript(js,null));}
    @Override protected void onActivityResult(int code,int result,Intent data){
        super.onActivityResult(code,result,data);
        if(code==2 && chooser!=null){
            chooser.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(result,data));
            chooser=null;
        }
        if(code==1 && result==RESULT_OK && data!=null){
            try(OutputStream stream=getContentResolver().openOutputStream(data.getData())){
                stream.write(pending);
            }catch(Exception e){Toast.makeText(this,"Ошибка записи",Toast.LENGTH_LONG).show();}
        }
    }
}





