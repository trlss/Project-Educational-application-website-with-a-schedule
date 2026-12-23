package ru.school.calendar;

import android.util.Log;
import org.json.JSONArray;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.URL;
import javax.net.ssl.HttpsURLConnection;

public final class HolidayApi {
    // Публичный API без ключа. На сервер отправляются только год и код страны.
    public static final String BASE = "https://date.nager.at/api/v3/PublicHolidays/";

    public static String fetch(int year) throws Exception {
        String url = BASE + year + "/RU";
        Log.i("CollegeAPI", "GET " + url);
        HttpsURLConnection connection = (HttpsURLConnection) new URL(url).openConnection();
        connection.setRequestMethod("GET");
        connection.setConnectTimeout(12000);
        connection.setReadTimeout(12000);
        connection.setUseCaches(false);
        try {
            int status = connection.getResponseCode();
            Log.i("CollegeAPI", "HTTP " + status);
            if (status != 200) throw new java.io.IOException("HTTP " + status);
            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(connection.getInputStream(), "UTF-8"))) {
                StringBuilder body = new StringBuilder();
                String line;
                while ((line = reader.readLine()) != null) body.append(line);
                JSONArray holidays = new JSONArray(body.toString());
                Log.i("CollegeAPI", "Получено записей: " + holidays.length());
                return holidays.toString();
            }
        } finally {
            connection.disconnect();
        }
    }
}
