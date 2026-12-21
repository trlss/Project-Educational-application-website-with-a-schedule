import http.client
import json

failed = False
for path, expected in [("/health", 200), ("/api/v1/departments", 200), ("/", 404)]:
    conn = http.client.HTTPConnection("127.0.0.1", 5080, timeout=3)
    try:
        conn.request("GET", path)
        response = conn.getresponse()
        body = response.read()
        ok = response.status == expected
        if path == "/health" and ok:
            ok = json.loads(body).get("status") == "ok"
        print(path, response.status, "OK" if ok else "CHECK")
        failed |= not ok
    except (OSError, ValueError, AttributeError, http.client.HTTPException) as error:
        print(path, error)
        failed = True
    finally:
        conn.close()
raise SystemExit(int(failed))
