"""
seed.py — loads a lab's reference data through ITS API (not straight into the DB).

The schema is the learner's, so the harness does not know it and talks to the
service only through the contract. Steps are described in <lab>/fixtures/seed.json:

  [
    {"method": "PUT",  "path": "/countries/{code}", "file": "countries.json", "exclude": ["code"]},
    {"method": "POST", "path": "/interests",        "file": "interests.json"}
  ]

- path is filled in from the fields of each record ({code} → record["code"])
- exclude lists the fields removed from the request body (they are already in the path)
- any 2xx and 409 (already exists) count as success: seeding is idempotent

Usage: python seed.py <lab_dir> <base_url> [file ...]
  file ... — load only these fixture files (e.g. countries.json); default: all of seed.json
Standard library only: it runs in a bare python:3.12-slim.
"""
import json
import sys
import urllib.error
import urllib.request
from pathlib import Path


def call(method, url, body):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return resp.status, resp.read().decode(errors="replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")


def main():
    if len(sys.argv) < 3:
        sys.exit("usage: seed.py <lab_dir> <base_url> [file ...]")
    lab, base = Path(sys.argv[1]), sys.argv[2].rstrip("/")
    only = set(sys.argv[3:])
    plan_file = lab / "fixtures" / "seed.json"
    if not plan_file.exists():
        print("seed: no fixtures/seed.json in this lab, nothing to load")
        return
    failed = 0
    plan = json.loads(plan_file.read_text())
    unknown = only - {step["file"] for step in plan}
    if unknown:
        sys.exit(f"seed: not in seed.json: {', '.join(sorted(unknown))}")
    for step in plan:
        if only and step["file"] not in only:
            continue
        records = json.loads((lab / "fixtures" / step["file"]).read_text())
        exclude = set(step.get("exclude", []))
        ok = skipped = 0
        for rec in records:
            path = step["path"].format(**rec)
            body = {k: v for k, v in rec.items() if k not in exclude}
            try:
                status, text = call(step["method"], base + path, body)
            except (urllib.error.URLError, OSError) as e:
                sys.exit(f"seed: {base} is unreachable: {e}. Is the app running?")
            if 200 <= status < 300:
                ok += 1
            elif status == 409:
                skipped += 1
            else:
                failed += 1
                print(f"  ✗ {step['method']} {path} → {status}: {text[:300]}")
        print(f"seed: {step['method']} {step['path']:<24} {step['file']:<18} "
              f"ok={ok} already_existed={skipped}")
    if failed:
        sys.exit(f"seed: {failed} request(s) failed — reference data is not fully loaded")


if __name__ == "__main__":
    main()
