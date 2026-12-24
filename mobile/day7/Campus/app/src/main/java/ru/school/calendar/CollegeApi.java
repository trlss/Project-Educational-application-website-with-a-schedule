package ru.school.calendar;

import com.google.gson.*;
import fi.iki.elonen.NanoHTTPD;
import java.io.*;
import java.net.*;
import java.time.*;
import java.time.temporal.ChronoUnit;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicLong;

/** Локальный API. Не записывает переданные данные на диск. */
public final class CollegeApi extends NanoHTTPD {
    public static final int PORT = 18746;
    private final AtomicLong counter = new AtomicLong();
    private volatile long lastUse = System.currentTimeMillis();

    public CollegeApi() { super("127.0.0.1", PORT); }

    private Response json(Response.Status status, String body) {
        Response r = newFixedLengthResponse(status, "application/json; charset=utf-8", body);
        r.addHeader("Access-Control-Allow-Origin", "null");
        r.addHeader("Access-Control-Allow-Methods", "POST, OPTIONS");
        r.addHeader("Access-Control-Allow-Headers", "Content-Type");
        r.addHeader("Cache-Control", "no-store");
        return r;
    }

    @Override public Response serve(IHTTPSession request) {
        if (!"/api/college".equals(request.getUri()))
            return json(Response.Status.NOT_FOUND, "{}");
        lastUse = System.currentTimeMillis();
        if (request.getMethod() == Method.OPTIONS)
            return json(Response.Status.OK, "{}");
        if (request.getMethod() != Method.POST)
            return json(Response.Status.METHOD_NOT_ALLOWED, "{}");
        try {
            int length = Integer.parseInt(request.getHeaders().get("content-length"));
            if (length <= 0 || length > 512000) throw new IOException();
            byte[] bytes = new byte[length];
            new DataInputStream(request.getInputStream()).readFully(bytes);
            JsonObject input = JsonParser.parseString(new String(bytes, StandardCharsets.UTF_8)).getAsJsonObject();
            return json(Response.Status.OK, report(input).toString());
        } catch (Exception e) {
            return json(Response.Status.BAD_REQUEST, "{\"error\":\"Invalid college data\"}");
        }
    }

    private JsonObject report(JsonObject input) {
        LocalDate day = LocalDate.parse(input.get("date").getAsString());
        LocalDateTime now = LocalDateTime.now();
        JsonObject result = new JsonObject();
        result.addProperty("requestId", counter.incrementAndGet());
        result.addProperty("serverTime", now.toString());
        result.addProperty("date", day.toString());
        JsonArray groups = new JsonArray();
        for (JsonElement entry : input.getAsJsonArray("groups")) {
            JsonObject g = entry.getAsJsonObject();
            LocalDate start = LocalDate.parse(g.get("start").getAsString());
            LocalDate end = LocalDate.parse(g.get("graduation").getAsString());
            LocalDate next = LocalDate.parse(g.get("intake").getAsString());
            g.addProperty("status", day.isBefore(start) ? "Ожидает начала" :
                day.isAfter(end) ? "Выпущена" : day.equals(end) ? "День выпуска" : "Учится");
            g.addProperty("daysToGraduation", ChronoUnit.DAYS.between(day, end));
            g.addProperty("daysToIntake", ChronoUnit.DAYS.between(day, next));
            String finish = "";
            int total = 0;
            for (JsonElement item : g.getAsJsonArray("pairs")) {
                JsonObject pair = item.getAsJsonObject();
                String[] hours = pair.get("time").getAsString().split("-");
                if (pair.get("status").getAsString().equals("Отмена") || hours.length != 2) continue;
                if (hours[1].compareTo(finish) > 0) finish = hours[1];
                total++;
                LocalDateTime a = day.atTime(LocalTime.parse(hours[0]));
                LocalDateTime b = day.atTime(LocalTime.parse(hours[1]));
                pair.addProperty("phase", now.isBefore(a) ? "Предстоит" : now.isBefore(b) ? "Идёт" : "Завершена");
            }
            g.addProperty("pairCount", total);
            g.addProperty("finish", finish);
            groups.add(g);
        }
        result.add("groups", groups);
        return result;
    }

    // Для College Preview на ноутбуке. После 45 минут без запросов сервер завершается.
    public static void main(String[] args) throws Exception {
        CollegeApi api = new CollegeApi();
        try { api.start(5000, true); } catch (BindException alreadyRunning) { return; }
        while (System.currentTimeMillis() - api.lastUse < 2700000L) Thread.sleep(30000);
        api.stop();
    }
}
