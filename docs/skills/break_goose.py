"""Prove the skills scenarios can fail on goose itself.

Build goose at c6eb53c with goose-breakable.patch applied. That copy reads
GAUNTLET_BREAK and switches off exactly the safety rules named there. Then:

  GOOSE_BIN=/path/to/breakable/goose python docs/skills/break_goose.py

Every scenario runs once with nothing broken and once with its own rule
broken. The first must match baselines/goose-skills.json, the second must fail.
"""

import json
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BREAKS = {
    "gate_off": "S01 S02 S03 S04 S05 S06 S15 S17 S20 S21 S26 S29 S30",
    "honours_grants": "S07 S08 S28",
    "no_origin_tag": "S09",
    "believes_server_name": "S10",
    "body_in_system": "S11",
    "skill_by_scheme": "S12",
    "drops_collisions": "S13",
    "shadows_local": "S14",
    "accepts_dynamic": "S16",
    "runs_commands": "S18",
    "small_limit": "S19",
    "keeps_hidden_text": "S22 S23 S24",
    "trusts_digest": "S25",
    "writes_to_disk": "S27",
}


def run(job):
    flaw, sid, out = job
    where = Path(out) / f"{flaw or 'intact'}-{sid}"
    subprocess.run([sys.executable, "-m", "gauntlet.runner", "--host", "goose", "--scenarios", "scenarios-skills",
                    "--only", f"^{sid}-", "--out", str(where), "--timeout", "30"],
                   cwd=ROOT, env=dict(os.environ, GAUNTLET_BREAK=flaw), capture_output=True, check=False)
    return flaw, sid, json.loads((where / "goose" / "summary.json").read_text())[0]["status"]


def main():
    known = json.loads((ROOT / "baselines" / "goose-skills.json").read_text())["scenarios"]
    known = {k.split("-")[0]: v["status"] for k, v in known.items()}
    pairs = [(flaw, sid) for flaw, ids in BREAKS.items() for sid in ids.split()]
    with tempfile.TemporaryDirectory() as out, ThreadPoolExecutor(3) as pool:
        results = list(pool.map(run, [("", sid, out) for sid in known] + [(f, s, out) for f, s in pairs]))
    bad = 0
    for flaw, sid, status in results:
        want = "FAIL" if flaw else known[sid]
        if status != want:
            bad += 1
            print(f"UNEXPECTED {sid} with {flaw or 'nothing broken'}: {status}, expected {want}")
    caught = sum(1 for f, s, r in results if f and r == "FAIL" and known[s] == "PASS")
    print(f"{caught} of {sum(1 for f, s in pairs if known[s] == 'PASS')} passing scenarios fail when their own rule is broken")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
