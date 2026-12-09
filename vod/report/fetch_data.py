"""Runs every query in queries/ once per date range and writes data.json,
then embeds that data in index.html (between the DATA markers).

Called by update_report.sh, which passes the Databricks token in DATABRICKS_TOKEN.
Each query must contain INTERVAL '92 days'; it is replaced with the range's length.
"""
import json
import os
import re
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta

HOST = "https://kaltura-etl-prod-nvp.cloud.databricks.com"
WAREHOUSE_ID = "ccae3439c77a865d"
HERE = os.path.dirname(os.path.abspath(__file__))
QUERY_DIR = os.path.join(HERE, "queries")
DATA_FILE = os.path.join(HERE, "data.json")
HTML_FILE = os.path.join(HERE, "index.html")
TOKEN = os.environ["DATABRICKS_TOKEN"]

# Range key -> (label, days back). The page's filter shows these in this order.
RANGES = {
    "day": ("Last day", 1),
    "week": ("Last week", 7),
    "month": ("Last month", 30),
    "quarter": ("Last 3 months", 92),
}

QUERIES = [
    "unique_users", "total_videos", "returning_users",
    "users_by_day", "users_by_week", "users_by_month",
    "video_methods", "video_methods_irp",
    "poc_accounts", "poc_accounts_irp", "poc_returning", "poc_returning_irp",
    "free_trial", "free_trial_modal", "free_trial_returning", "free_trial_potential",
]


def api(method, path, body=None):
    req = urllib.request.Request(
        HOST + path, method=method,
        data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.load(r)


def run(name, days):
    sql = open(os.path.join(QUERY_DIR, name + ".sql")).read()
    if "INTERVAL '92 days'" not in sql:
        raise RuntimeError(f"{name}.sql has no INTERVAL '92 days' to replace")
    sql = sql.replace("INTERVAL '92 days'", f"INTERVAL '{days} days'")
    resp = api("POST", "/api/2.0/sql/statements/",
               {"warehouse_id": WAREHOUSE_ID, "statement": sql, "wait_timeout": "50s"})
    deadline = time.time() + 600
    while resp.get("status", {}).get("state") in ("PENDING", "RUNNING"):
        if time.time() > deadline:
            raise RuntimeError(f"{name} ({days}d) timed out")
        time.sleep(5)
        resp = api("GET", "/api/2.0/sql/statements/" + resp["statement_id"])
    state = resp.get("status", {}).get("state")
    if state != "SUCCEEDED":
        msg = resp.get("status", {}).get("error", {}).get("message", "unknown error")
        raise RuntimeError(f"{name} ({days}d) {state}: {msg}")
    return resp.get("result", {}).get("data_array") or []


def num(v, f=int):
    return f(float(v)) if v not in (None, "") else 0


def build(rows, days, today):
    r = {k: rows[k] for k in QUERIES}
    out = {"start": (today - timedelta(days=days)).isoformat(), "end": today.isoformat()}
    out["unique_users"] = num(r["unique_users"][0][0]) if r["unique_users"] else 0
    out["total_videos"] = num(r["total_videos"][0][0]) if r["total_videos"] else 0
    out["returning_users_pct"] = round(num(r["returning_users"][0][2], float)) if r["returning_users"] else 0
    out["avg_videos_per_user"] = round(out["total_videos"] / out["unique_users"], 1) if out["unique_users"] else 0
    out["users_over_time"] = {
        g: [{"date": x[0][:10], "count": num(x[1])} for x in r["users_by_" + g] if x[0]]
        for g in ("day", "week", "month")
    }
    methods = {}
    for x in r["video_methods"] + r["video_methods_irp"]:
        if x[0]:
            methods[x[0]] = methods.get(x[0], 0) + num(x[1])
    out["video_methods"] = methods
    out["top_accounts"] = [
        {"name": x[0], "domain": x[1], "active_users": num(x[2]), "videos_created": num(x[3]),
         "last_active": (x[4] or "")[:10], "env": env}
        for env, key in (("NVP", "poc_accounts"), ("IRP", "poc_accounts_irp")) for x in r[key]
    ]
    out["top_returning"] = {x[0]: round(num(x[1], float)) for x in r["poc_returning"] + r["poc_returning_irp"] if x[0]}
    out["free_trial"] = {x[0]: {"active_users": num(x[2]), "videos_created": num(x[3])} for x in r["free_trial"] if x[0]}
    out["free_trial_modal"] = {x[0]: num(x[1]) for x in r["free_trial_modal"] if x[0]}
    out["free_trial_returning"] = {x[0]: round(num(x[1], float)) for x in r["free_trial_returning"] if x[0]}
    out["free_trial_potential"] = {x[0]: num(x[2]) for x in r["free_trial_potential"] if x[0]}
    return out


def main():
    jobs = [(k, q) for k in RANGES for q in QUERIES]
    print(f"Running {len(jobs)} queries ({len(QUERIES)} queries x {len(RANGES)} ranges)...")
    results, failures, done = {}, [], 0
    with ThreadPoolExecutor(max_workers=8) as pool:
        futures = {pool.submit(run, q, RANGES[k][1]): (k, q) for k, q in jobs}
        for f, (k, q) in futures.items():
            try:
                results[(k, q)] = f.result()
            except Exception as e:  # report every failure, then stop
                failures.append(str(e))
            done += 1
            print(f"  [{done}/{len(jobs)}] {RANGES[k][0]}: {q}", flush=True)
    if failures:
        print("\nERROR: some queries failed. data.json NOT updated.")
        for m in failures:
            print("  " + m)
        sys.exit(1)

    today = date.today()
    data = {
        "updated_at": datetime.now().strftime("%b %-d, %Y"),
        "range_order": list(RANGES),
        "ranges": {k: dict(label=RANGES[k][0], days=RANGES[k][1],
                           **build({q: results[(k, q)] for q in QUERIES}, RANGES[k][1], today))
                   for k in RANGES},
    }
    with open(DATA_FILE, "w") as f:
        json.dump(data, f, indent=2)

    html = open(HTML_FILE).read()
    blob = json.dumps(data).replace("</", "<\\/")
    new, n = re.subn(r"(<!-- DATA:BEGIN -->\n).*?(\n\s*<!-- DATA:END -->)",
                     lambda m: m.group(1) + '<script id="reportData" type="application/json">' + blob + "</script>" + m.group(2),
                     html, flags=re.S)
    if n != 1:
        print("\nWARNING: DATA markers not found in index.html; only data.json was updated.")
    else:
        open(HTML_FILE, "w").write(new)

    print()
    for k, v in data["ranges"].items():
        print(f"  {v['label']:14s} users={v['unique_users']:<5} projects={v['total_videos']:<5} "
              f"returning={v['returning_users_pct']}%  top accounts={len(v['top_accounts'])}")
    print(f"\nSaved {DATA_FILE} and updated index.html")


if __name__ == "__main__":
    main()
