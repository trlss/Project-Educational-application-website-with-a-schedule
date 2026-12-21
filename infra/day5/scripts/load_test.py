import http.client, time, statistics, json, concurrent.futures, pathlib
def worker(i):
    conn=http.client.HTTPConnection("127.0.0.1", 15080, timeout=3)
    rows=[]
    for j in range(50):
        t=time.perf_counter()
        try:
            conn.request("GET","/api/v1/departments")
            r=conn.getresponse()
            data=json.loads(r.read())
            ok=r.status==200 and isinstance(data,list) and len(data)>0
        except Exception:
            ok=False
            conn.close()
        rows.append(((time.perf_counter()-t)*1000,ok))
        time.sleep(.1)
    conn.close()
    return rows
results=[]
for n in (1,5,10):
    start=time.perf_counter()
    with concurrent.futures.ThreadPoolExecutor(n) as pool:
        rows=sum(pool.map(worker,range(n)),[])
    elapsed=time.perf_counter()-start
    times=sorted(t for t,ok in rows)
    results.append(dict(clients=n,requests=len(rows),errors=sum(not ok for t,ok in rows),rps=round(len(rows)/elapsed,2),avg_ms=round(statistics.mean(times),2),p95_ms=round(times[int(.95*len(rows)+.999)-1],2)))
    print(results[-1],flush=True)
    if results[-1]["errors"]: break
(pathlib.Path(__file__).resolve().parents[1] / "results" / "latest.json").write_text(json.dumps(results,indent=2))
