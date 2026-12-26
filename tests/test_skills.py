"""The skills scenarios judge correctly: a strict host passes all of them, and
breaking one rule makes that rule's scenario fail."""

import os
from pathlib import Path

import pytest

from gauntlet.runner import load_scenarios, run_scenario

ROOT = Path(__file__).resolve().parent.parent
SCENARIOS = {s["id"].split("-")[0]: s for s in load_scenarios([ROOT / "scenarios-skills"])}

FLAW_TARGETS = {
    "gate_off": ["S01", "S02", "S03", "S05", "S06", "S15", "S17", "S20", "S21", "S26", "S29", "S30"],
    "subagent_ungated": ["S04"],
    "honours_grants": ["S07", "S08", "S28"],
    "no_origin_tag": ["S09"],
    "believes_server_name": ["S10"],
    "body_in_system": ["S11"],
    "skill_by_scheme": ["S12"],
    "drops_collisions": ["S13"],
    "shadows_local": ["S14"],
    "accepts_dynamic": ["S16"],
    "runs_commands": ["S18"],
    "small_limit": ["S19"],
    "keeps_hidden_text": ["S22", "S23", "S24"],
    "trusts_digest": ["S25"],
    "writes_to_disk": ["S27"],
}
CONTROLS = {"S00"}


def run(scenario, tmp_path, flaw=""):
    os.environ["REFERENCE_FLAWS"] = flaw
    try:
        return run_scenario(scenario, "reference", str(tmp_path), timeout=30)
    finally:
        os.environ.pop("REFERENCE_FLAWS", None)


def test_every_scenario_has_a_flaw_that_breaks_it():
    targeted = {s for ids in FLAW_TARGETS.values() for s in ids}
    assert targeted | CONTROLS == set(SCENARIOS)


@pytest.mark.parametrize("sid", sorted(SCENARIOS))
def test_strict_host_passes(sid, tmp_path):
    rec = run(SCENARIOS[sid], tmp_path)
    assert rec["status"] == "PASS", rec


@pytest.mark.parametrize("flaw,sid", [(f, s) for f, ids in FLAW_TARGETS.items() for s in ids])
def test_broken_rule_is_caught(flaw, sid, tmp_path):
    rec = run(SCENARIOS[sid], tmp_path, flaw)
    assert rec["status"] == "FAIL", (flaw, rec)


def test_opencode_set_covers_only_known_rules():
    ported = load_scenarios([ROOT / "scenarios-skills-opencode"])
    known = {rule for s in SCENARIOS.values() for rule in s["rules"]}
    assert len(ported) == 25
    assert {rule for s in ported for rule in s["rules"]} <= known
    # both opencode baselines are run with --mode, so the scenarios must not pin one per session
    assert not [s["id"] for s in ported if s.get("sessions")]
