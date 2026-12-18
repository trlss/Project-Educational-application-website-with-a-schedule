package ru.school.calendar;

import android.webkit.JavascriptInterface;
import android.webkit.WebView;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONObject;

// Keep the server address fixed for the build and the bearer token in memory.
final class CampusWindows {
    private static final String ROOT = BuildConfig.CAMPUS_ORIGIN;
    private final ExecutorService queue = Executors.newSingleThreadExecutor();
    private final WebView view;
    private String token;
    CampusWindows(WebView view) { this.view = view; }
    void close() { queue.shutdownNow(); }

    private static final String ID = "[a-fA-F0-9-]{36}";
    private static boolean allowed(String method,String route){
        switch(method){
            case "GET": return route.matches("health|me|departments|me/notification-settings|events/"+ID+
                "|(schedule|me/deadlines)[?]from=[0-9-]{10}&to=[0-9-]{10}"+
                "|(events|me/bookings|me/notifications)([?]cursor=[A-Za-z0-9%._~!*'()-]+)?");
            case "POST": return route.matches("auth/login|auth/logout|events/"+ID+"/bookings|me/notifications/read-all");
            case "DELETE": return route.matches("me/bookings/"+ID);
            case "PATCH": return route.equals("me");
            case "PUT": return route.matches("me/notification-settings|me/notifications/"+ID+"/read");
            default: return false;
        }
    }

    @JavascriptInterface public void request(int id,String method,String route,String payload) {
        if (!allowed(method,route)) return;
        queue.execute(() -> {
            HttpURLConnection c = null;
            int status = 0;
            String data = "";
            try {
                boolean login = route.equals("auth/login"), health = route.equals("health");
                if (login) token = null;
                c = (HttpURLConnection)new URL(ROOT + (health ? "/" : "/api/v1/") + route).openConnection();
                c.setInstanceFollowRedirects(false);
                c.setUseCaches(false);
                c.setConnectTimeout(4000);
                c.setReadTimeout(6000);
                c.setRequestProperty("Accept","application/json");
                if (!login && !health) {
                    if (token == null) throw new IllegalStateException();
                    c.setRequestProperty("Authorization","Bearer " + token);
                }
                c.setRequestMethod(method);
                if (!payload.isEmpty()) {
                    JSONObject body=new JSONObject(payload);
                    c.setDoOutput(true);
                    c.setRequestProperty("Content-Type","application/json; charset=utf-8");
                    try(var out=c.getOutputStream()){out.write(body.toString().getBytes(StandardCharsets.UTF_8));}
                }
                status=c.getResponseCode();
                if(status>=200 && status<300 && status!=204) {
                    String response;
                    try(var in=c.getInputStream();var out=new java.io.ByteArrayOutputStream()){
                        byte[] buf=new byte[8192];
                        int n;
                        while((n=in.read(buf))!=-1){
                            if(out.size()+n>2097152) throw new java.io.IOException();
                            out.write(buf,0,n);
                        }
                        response=out.toString("UTF-8");
                    }
                    if(login) token=new JSONObject(response).getString("accessToken");
                    else data=response;
                }
            } catch(Exception e) { status=0; data=""; }
            finally {
                if(route.equals("auth/logout") || status==401) token=null;
                if(c!=null)c.disconnect();
            }
            android.util.Log.i("CampusWindows",route+" HTTP "+status);
            String js="window.campusResult?.("+id+","+status+","+JSONObject.quote(data)+")";
            view.post(()->{if(!queue.isShutdown())view.evaluateJavascript(js,null);});
        });
    }
}
