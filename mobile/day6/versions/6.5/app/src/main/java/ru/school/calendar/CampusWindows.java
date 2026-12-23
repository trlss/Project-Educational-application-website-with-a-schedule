package ru.school.calendar;

import android.webkit.JavascriptInterface;
import android.webkit.WebView;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONObject;

final class CampusWindows {
    private static final String ROOT = BuildConfig.CAMPUS_ORIGIN;
    private static final String BASE = ROOT+"/api/v1/";
    private final android.content.SharedPreferences prefs;
    private volatile String token;
    private volatile long until;
    CampusWindows(WebView view) {
        this.view=view;
        java.io.File[] old=view.getContext().getCacheDir().listFiles((dir,n)->n.startsWith("hw-")&&n.endsWith(".part"));
        if(old!=null)for(var f:old)if(f.lastModified()<System.currentTimeMillis()-3600000L)f.delete();
        prefs=view.getContext().getSharedPreferences("campus_session",0);
        until=prefs.getLong("until",0);
        if(until>System.currentTimeMillis())try {
            var cipher=javax.crypto.Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(javax.crypto.Cipher.DECRYPT_MODE,key(),new javax.crypto.spec.GCMParameterSpec(128,decode("iv")));
            cipher.updateAAD(BASE.getBytes(StandardCharsets.UTF_8));
            token=new String(cipher.doFinal(decode("session")),StandardCharsets.UTF_8);
        } catch(Exception ignored){clear();} listen();
    }
    private byte[] decode(String field){
        return android.util.Base64.decode(prefs.getString(field,""),2);
    }
    private java.security.Key key() throws Exception {
        var store=java.security.KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        String alias="campus_https";
        if(store.containsAlias(alias))return store.getKey(alias,null);
        var gen=javax.crypto.KeyGenerator.getInstance("AES","AndroidKeyStore");
        gen.init(new android.security.keystore.KeyGenParameterSpec.Builder(alias,
            android.security.keystore.KeyProperties.PURPOSE_ENCRYPT | android.security.keystore.KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(android.security.keystore.KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(android.security.keystore.KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return gen.generateKey();
    }
    private void save(JSONObject result)throws Exception {
        var cipher=javax.crypto.Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(javax.crypto.Cipher.ENCRYPT_MODE,key());
        cipher.updateAAD(BASE.getBytes(StandardCharsets.UTF_8));
        String value=result.getString("accessToken");
        byte[] encrypted=cipher.doFinal(value.getBytes(StandardCharsets.UTF_8));
        until=System.currentTimeMillis()+1000L*result.getLong("expiresIn");
        prefs.edit().putLong("until",until).putString("iv",android.util.Base64.encodeToString(cipher.getIV(),2))
            .putString("session",android.util.Base64.encodeToString(encrypted,2)).apply();
        token=value;
    }
    @JavascriptInterface public synchronized void cacheWeek(String json){
        if(!hasSession()||!prefs.contains("session")||json.length()>2000000)return;
        try{
            var cipher=javax.crypto.Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(javax.crypto.Cipher.ENCRYPT_MODE,key());
            cipher.updateAAD((BASE+"week:"+prefs.getString("session","")).getBytes(StandardCharsets.UTF_8));
            byte[] data=cipher.doFinal(json.getBytes(StandardCharsets.UTF_8));
            prefs.edit().putString("week",android.util.Base64.encodeToString(data,2))
                .putLong("weekTime",System.currentTimeMillis()).putString("weekIv",android.util.Base64.encodeToString(cipher.getIV(),2)).apply();
        }catch(Exception ignored){prefs.edit().remove("week").apply();}
    }
    @JavascriptInterface public synchronized String cachedWeek(){
        return hasSession()?readWeek():"";
    }
    private boolean freshWeek(){
        long age=System.currentTimeMillis()-prefs.getLong("weekTime",0);
        return prefs.contains("week")&&age>=0&&age<604800000L;
    }
    @JavascriptInterface public boolean canPreview(){
        return !hasSession()&&freshWeek()&&view.getContext().getSystemService(android.app.KeyguardManager.class).isDeviceSecure();
    }
    @JavascriptInterface public void preview(){
        if(!canPreview())return;
        String snapshot=prefs.getString("session","");
        view.post(()->{
            var ctx=view.getContext();
            var prompt=new android.hardware.biometrics.BiometricPrompt.Builder(ctx)
                .setTitle("Сохранённое расписание")
                .setAllowedAuthenticators(android.hardware.biometrics.BiometricManager.Authenticators.DEVICE_CREDENTIAL)
                .build();
            prompt.authenticate(new android.os.CancellationSignal(),ctx.getMainExecutor(),
                new android.hardware.biometrics.BiometricPrompt.AuthenticationCallback(){
                    @Override public void onAuthenticationSucceeded(android.hardware.biometrics.BiometricPrompt.AuthenticationResult result){
                        if(!canPreview()||!snapshot.equals(prefs.getString("session","")))return;
                        view.evaluateJavascript("previewWeek65("+JSONObject.quote(readWeek())+")",null);
                    }
                });
        });
    }
    private synchronized String readWeek(){
        if(!freshWeek())return "";
        try{
            var cipher=javax.crypto.Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(javax.crypto.Cipher.DECRYPT_MODE,key(),new javax.crypto.spec.GCMParameterSpec(128,decode("weekIv")));
            cipher.updateAAD((BASE+"week:"+prefs.getString("session","")).getBytes(StandardCharsets.UTF_8));
            return new String(cipher.doFinal(decode("week")),StandardCharsets.UTF_8);
        }catch(Exception ignored){return "";}
    }
    private final java.util.concurrent.atomic.AtomicInteger watcher=new java.util.concurrent.atomic.AtomicInteger();
    private volatile HttpURLConnection push;
    private void stopPush(){
        watcher.incrementAndGet();
        var pending=push;
        if(pending!=null)new Thread(pending::disconnect).start();
    }
    @JavascriptInterface public void alerts(boolean enabled){
        stopPush();
        prefs.edit().putBoolean("alerts",enabled).apply();
        var activity=(MainActivity)view.getContext();
        if(!enabled){view.post(()->view.evaluateJavascript("toast('Уведомления отключены')",null));return;}
        if(android.os.Build.VERSION.SDK_INT>=33&&activity.checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=android.content.pm.PackageManager.PERMISSION_GRANTED){
            view.post(()->activity.requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"},65));
            return;
        }
        listen();
        view.post(()->view.evaluateJavascript("toast('Уведомления включены')",null));
    }
    private void listen(){
        if(!hasSession()||!prefs.getBoolean("alerts",false))return;
        int n=watcher.incrementAndGet();
        final String owner=token;
        var ctx=view.getContext();
        var nm=ctx.getSystemService(android.app.NotificationManager.class);
        nm.createNotificationChannel(new android.app.NotificationChannel("updates","Обновления колледжа",android.app.NotificationManager.IMPORTANCE_DEFAULT));
        new Thread(()->{
            while(n==watcher.get()&&owner==token&&hasSession()){
                HttpURLConnection c=null;
                try{
                    c=(HttpURLConnection)new URL(BASE+"mobile/push").openConnection();
                    push=c;
                    c.setInstanceFollowRedirects(false);
                    c.setConnectTimeout(6000);c.setReadTimeout(49000);
                    c.setRequestProperty("Authorization","Bearer "+owner);
                    int status=c.getResponseCode();
                    if(status==401||status==403||status==404)return;
                    if(status==200&&n==watcher.get()&&owner==token){
                        var intent=new android.content.Intent(ctx,MainActivity.class).addFlags(android.content.Intent.FLAG_ACTIVITY_SINGLE_TOP|android.content.Intent.FLAG_ACTIVITY_CLEAR_TOP);
                        var open=android.app.PendingIntent.getActivity(ctx,65,intent,android.app.PendingIntent.FLAG_IMMUTABLE);
                        var notice=new android.app.Notification.Builder(ctx,"updates")
                            .setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle("jornal_sw")
                            .setContentText("Новое уведомление колледжа").setContentIntent(open).setAutoCancel(true).build();
                        if(android.os.Build.VERSION.SDK_INT<33||ctx.checkSelfPermission("android.permission.POST_NOTIFICATIONS")==android.content.pm.PackageManager.PERMISSION_GRANTED)
                            nm.notify(65,notice);
                    }
                    if(status==204)continue;
                }catch(Exception ignored){}finally{if(c!=null)c.disconnect();}
                try{Thread.sleep(5000);}catch(InterruptedException e){return;}
            }
        },"CollegeUpdates").start();
    }
    private void clear(){stopPush();view.getContext().getSystemService(android.app.NotificationManager.class).cancel(65);token=null;until=0;prefs.edit().clear().apply();}
    @JavascriptInterface public boolean hasSession(){return token!=null && until>System.currentTimeMillis();}
    @JavascriptInterface public void download(String key,String name){
        if(!key.matches("[a-zA-Z0-9._-]+")||key.contains(".."))return;
        queue.execute(()->{
            var resolver=view.getContext().getContentResolver();
            android.net.Uri uri=null;
            HttpURLConnection c=null;
            boolean ok=false;
            try{
                if(!hasSession())throw new java.io.IOException();
                c=(HttpURLConnection)new URL(BASE+"desktop/files/"+key).openConnection();
                c.setInstanceFollowRedirects(false);
                c.setUseCaches(false);
                c.setConnectTimeout(10000);c.setReadTimeout(30000);
                c.setRequestProperty("Authorization","Bearer "+token);
                int status=c.getResponseCode();
                android.util.Log.i("CampusWindows","GET desktop/files/{key} HTTP "+status);
                if(status==401){clear();view.post(()->view.evaluateJavascript("startLogin(4)",null));}
                if(status!=200)throw new java.io.IOException();
                var values=new android.content.ContentValues();
                values.put("_display_name",new java.io.File(name).getName());
                values.put("mime_type",c.getContentType()==null?"application/octet-stream":c.getContentType());
                values.put("is_pending",1);
                uri=resolver.insert(android.provider.MediaStore.Downloads.EXTERNAL_CONTENT_URI,values);
                if(uri==null)throw new java.io.IOException();
                try(var in=c.getInputStream();var out=resolver.openOutputStream(uri)){
                    byte[] buf=new byte[16384];int n;
                    while((n=in.read(buf))!=-1)out.write(buf,0,n);
                }
                values.clear();values.put("is_pending",0);
                ok=resolver.update(uri,values,null,null)>0;
            }catch(Exception ignored){}finally{
                if(c!=null)c.disconnect();
                if(!ok&&uri!=null)resolver.delete(uri,null,null);
                String message=ok?"Файл в Загрузках":"Не удалось скачать файл";
                view.post(()->android.widget.Toast.makeText(view.getContext(),message,android.widget.Toast.LENGTH_SHORT).show());
            }
        });
    }
    private final ExecutorService queue = Executors.newSingleThreadExecutor();
    private final WebView view;

    private final java.util.concurrent.atomic.AtomicInteger generation=new java.util.concurrent.atomic.AtomicInteger();
    private volatile HttpURLConnection signingIn;
    @JavascriptInterface public void cancelLogin(){
        generation.incrementAndGet();
        HttpURLConnection previous=signingIn;
        if(previous!=null)new Thread(previous::disconnect).start();
        clear();
    }
    private static final long MAX_FILE=104857600L;
    private java.io.File staging;
    private String uploadId,uploadOwner;
    private long expected;

    @JavascriptInterface public synchronized String beginFile(long bytes){
        if(!hasSession()||staging!=null||bytes<1||bytes>MAX_FILE)return "";
        try {
            staging=java.io.File.createTempFile("hw-", ".part",view.getContext().getCacheDir());
            expected=bytes;
            uploadOwner=token;
            uploadId=java.util.UUID.randomUUID().toString();
            return uploadId;
        }catch(java.io.IOException e){return "";}
    }
    @JavascriptInterface public synchronized boolean appendFile(String id,String chunk){
        if(staging==null||!uploadId.equals(id)||uploadOwner!=token||chunk.length()>360000)return false;
        try(java.io.FileOutputStream stream=new java.io.FileOutputStream(staging,true)){
            byte[] data=android.util.Base64.decode(chunk,android.util.Base64.NO_WRAP);
            if(staging.length()+data.length>expected)return false;
            stream.write(data);
            return true;
        }catch(Exception e){return false;}
    }
    @JavascriptInterface public synchronized void discardFile(String id){
        if(staging!=null&&uploadId.equals(id)){
            staging.delete();staging=null;uploadOwner=null;uploadId=null;
        }
    }
    private synchronized java.io.File takeFile(String id) throws java.io.IOException {
        if(staging==null||!uploadId.equals(id)||uploadOwner!=token||expected!=staging.length())throw new java.io.IOException();
        java.io.File result=staging;staging=null;uploadOwner=null;uploadId=null;return result;
    }
    synchronized void close() {stopPush();discardFile(uploadId);queue.shutdownNow();}

    private static final String ID = "[a-fA-F0-9-]{36}";
    private static boolean allowed(String method,String route){
        switch(method){
            case "GET": return route.matches("mobile/(history|curator|features)") || route.matches("teacher/lessons/"+ID+"/journal") || route.matches("planning/(week-check[?]date=[0-9-]{10}&source=(live|draft)|compare[?]date=[0-9-]{10})(&group=[a-zA-Z0-9%._~!*()-]{1,768})?") || route.matches("health|planning/draft|me|me/grades|me/assignments|me/submissions|departments|me/notification-settings|events/"+ID+
                "|(schedule|me/deadlines)[?]from=[0-9-]{10}&to=[0-9-]{10}"+
                "|(events|me/bookings|me/notifications)([?]cursor=[A-Za-z0-9%._~!*'()-]+)?");
            case "POST": return route.matches("mobile/(review|event)") || route.equals("teacher/assignments") || route.equals("desktop/files") || route.matches("planning/preview|planning/apply|me/curator-messages|auth/login|me/assignments/[A-Za-z0-9_-]+/submit|auth/logout|events/"+ID+"/bookings|me/notifications/read-all");
            case "DELETE": return route.matches("me/bookings/"+ID);
            case "PATCH": return route.equals("me");
            case "PUT": return route.matches("teacher/lessons/"+ID+"/students/"+ID+"/(grade|attendance)") || route.matches("me/notification-settings|me/notifications/"+ID+"/read");
            default: return false;
        }
    }

    @JavascriptInterface public void request(int id,String method,String route,String payload) {
        if (!allowed(method,route)) return;
        final boolean signing=route.equals("auth/login")||route.equals("me")&&method.equals("GET");
        final int attempt=generation.get();
        queue.execute(() -> {
            if(signing && generation.get()!=attempt)return;
            HttpURLConnection c = null;
            int status = 0;
            String data = "";
            try {
                boolean login = route.equals("auth/login"), health = route.equals("health");
                if (login) clear();
                boolean upload=route.equals("desktop/files");
                String path=route;
                if(upload){
                    String name=new JSONObject(payload).getString("name");
                    if(name.isEmpty()||name.length()>255)throw new IllegalArgumentException();
                    path+="?fileName="+android.net.Uri.encode(name);
                }
                c = (HttpURLConnection)new URL(ROOT + (health ? "/" : "/api/v1/") + path).openConnection();
                c.setInstanceFollowRedirects(false);
                c.setUseCaches(false);
                if(signing)signingIn=c;
                c.setConnectTimeout(signing?4500:10000);
                c.setReadTimeout(signing?6500:20000);
                c.setRequestProperty("Accept","application/json");
                if (!login && !health) {
                    if (!hasSession()) {status=401;throw new IllegalStateException();}
                    c.setRequestProperty("Authorization","Bearer " + token);
                }
                c.setRequestMethod(method);
                if (upload) {
                    var file=takeFile(new JSONObject(payload).getString("id"));
                    try(var input=new java.io.FileInputStream(file)){
                        c.setReadTimeout(120000);
                        c.setRequestProperty("Content-Type","application/octet-stream");
                        c.setFixedLengthStreamingMode(file.length());
                        c.setDoOutput(true);
                        try(var stream=c.getOutputStream()){
                            byte[] buffer=new byte[65536];int n;
                            while((n=input.read(buffer))!=-1)stream.write(buffer,0,n);
                        }
                    }finally{file.delete();}
                } else if (route.startsWith("planning/compare?")) {
                    String tag=new JSONObject(payload).getString("version");
                    if(!tag.matches("[\"][^\"\r\n]+[\"]")) throw new IllegalArgumentException();
                    c.setRequestProperty("If-Match",tag);
                    c.setReadTimeout(35000);
                } else if (!payload.isEmpty()) {
                    JSONObject body=new JSONObject(payload);
                    if(route.equals("planning/preview")||route.equals("planning/apply")){
                        String version=body.getString("version");
                        if(version.isEmpty()||version.contains("\r")||version.contains("\n"))throw new IllegalArgumentException();
                        c.setRequestProperty("If-Match",version);
                        body=body.getJSONObject("command");
                        // Stream fixed length to prevent the HTTP client replaying a buffered POST.
                        c.setFixedLengthStreamingMode(body.toString().getBytes(StandardCharsets.UTF_8).length);
                    }
                    c.setDoOutput(true);
                    c.setRequestProperty("Content-Type","application/json; charset=utf-8");
                    try(var out=c.getOutputStream()){out.write(body.toString().getBytes(StandardCharsets.UTF_8));}
                }
                status=c.getResponseCode();
                if(status>=400 && (route.startsWith("planning/")||route.equals("me/curator-messages"))){
                    try(var err=c.getErrorStream()){
                        if(err!=null){
                            byte[] buf=new byte[16384];
                            int n=0,count;
                            while(n<buf.length && (count=err.read(buf,n,buf.length-n))>0)n+=count;
                            data=new JSONObject(new String(buf,0,n,StandardCharsets.UTF_8)).optString("message","");
                        }
                    }catch(Exception ignored){data="";}
                }
                if(status>=200 && status<300 && status!=204) {
                    String response;
                    try(var in=c.getInputStream();var out=new java.io.ByteArrayOutputStream()){
                        byte[] buf=new byte[8192];
                        int n;
                        while((n=in.read(buf))!=-1){
                            if(out.size()+n>(route.startsWith("planning/")?16777216:2097152)) throw new java.io.IOException();
                            out.write(buf,0,n);
                        }
                        response=out.toString("UTF-8");
                    }
                    if(login) {
                        JSONObject result=new JSONObject(response);
                        String access=result.getString("accessToken");
                        long expiry=System.currentTimeMillis()+1000L*result.getLong("expiresIn");
                        try { save(result); }
                        catch(Exception storageError){
                            // Never persist an unencrypted token if the device keystore fails.
                            clear();
                            until=expiry;
                            token=access;
                            android.util.Log.w("CampusWindows","Session available in memory only");
                        }
                    }
                    else if(route.equals("desktop/files"))data=JSONObject.quote(response.trim());
                    else if(route.equals("planning/draft")){
                        data=new JSONObject().put("version",java.util.Objects.toString(c.getHeaderField("ETag"),""))
                            .put("draftData",new JSONObject(response)).toString();
                    } else if(route.startsWith("planning/week-check?") || route.startsWith("planning/compare?")){
                        data=new JSONObject(response).put("revisionTag",java.util.Objects.toString(c.getHeaderField("ETag"),"")).toString();
                    } else data=response;
                }
            } catch(Exception e) { if(status!=401){
                    if(e instanceof java.net.UnknownHostException)status=-1;
                    else if(e instanceof java.net.SocketTimeoutException)status=-2;
                    else if(e instanceof javax.net.ssl.SSLException)status=-3;
                    else if(e instanceof java.net.SocketException)status=-4;
                    else if(e instanceof org.json.JSONException)status=-5;
                    else status=0;
                }
                android.util.Log.w("CampusWindows",e.getClass().getSimpleName()); data=""; }
            finally {
                if(signing){
                    signingIn=null;
                    if(attempt!=generation.get())clear();
                }
                if(route.equals("auth/logout") || status==401) clear();
                if(c!=null)c.disconnect();
            }
            android.util.Log.i("CampusWindows",method+" "+route.replaceFirst("[?]cursor=.*","?cursor=…").replaceAll("[a-fA-F0-9-]{36}","{id}")+" HTTP "+status);
            String js="window.campusResult?.("+id+","+status+","+JSONObject.quote(data)+")";
            view.post(()->{if(!queue.isShutdown())view.evaluateJavascript(js,null);});
        });
    }
}


