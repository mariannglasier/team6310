"""Render the hosted CMS publication upgrade from the reviewed branch."""
import argparse
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = ROOT / "docs/sql/cms-publication-upgrade"
BASE = "5628f7b0e01579897a21dbea3f86328084ce08a7"
SOURCE = "26b0738d82e625bd5bd3bbbccd191ef6dd8bec42"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True)


def replace_once(sql, old, new):
    if sql.count(old) != 1:
        raise ValueError(f"Expected one source occurrence of {old!r}")
    return sql.replace(old, new)


def adapt(path, sql):
    if path.startswith("20261207000000"):
        sql = replace_once(sql, "public.cms_read_draft_core(uuid)",
                           "public.cms_read_draft_before_popup_events(uuid)")
        reader = " RETURN jsonb_build_object('workspace',to_jsonb(w),"
        sql = replace_once(sql, reader + "$a$",
                           " RETURN jsonb_build_object(\n 'workspace',to_jsonb(w),$a$")
        sql = replace_once(sql, "  original_hash:=md5(body);",
                           "  original_hash:=md5(body);\n  body:=replace(body,chr(13),'');")
    elif path.startswith("20261207140000"):
        # Hosted has no retention trigger. If one appears after this review,
        # the starting-state verifier fails rather than bypassing its guard.
        start = sql.index(",\n ('retention_private.stamp_run()'")
        end = sql.index("\n ) AS changes", start)
        sql = sql[:start] + sql[end:]
        sql = replace_once(sql, " plan:=cms_private.edition_delete_plan(p_source,p_target,p_mappings);\n IF p_fingerprint",
                           """ IF EXISTS (SELECT FROM public.game_data_refresh_runs WHERE published_version=p_source) THEN
  RAISE EXCEPTION 'A refresh log references this edition. Nothing was deleted.';
 END IF;
 plan:=cms_private.edition_delete_plan(p_source,p_target,p_mappings);
 IF p_fingerprint""")
    elif path.startswith("20261207160000"):
        # This intermediate helper is replaced and dropped within this package.
        sql = replace_once(sql, "run.last_gameplay_at", "run.started_at")
    elif path.startswith("20261207210000"):
        sql = replace_once(sql, "    AND (m.scenario_id", """    AND (NOT cms_private.has_bill_calendar(v) OR NOT EXISTS (
      SELECT 1 FROM public.scenario_bill_links l
      WHERE l.version_id=v AND l.scenario_id=s.scenario_id
    ))
    AND (m.scenario_id""")
    elif path.startswith("20261208000000"):
        sql = replace_once(sql, "    WHEN 'choices' THEN 'choice_id'",
                           "    WHEN 'choices' THEN 'choice_id'\n    WHEN 'popup_events' THEN 'popup_event_id'")
    return sql


def build():
    paths = git("diff", "--name-only", "--diff-filter=A",
                f"{BASE}^..{SOURCE}", "--", "supabase/migrations").splitlines()
    if len(paths) != 15:
        raise ValueError(f"Expected 15 publication rework migrations, found {len(paths)}")
    stages = []
    for path in sorted(paths):
        name = Path(path).name
        content = git("show", f"{SOURCE}:{path}").strip()
        if not content.startswith("BEGIN;") or not content.endswith("COMMIT;"):
            raise ValueError(f"Expected an explicit transaction in {name}")
        sql = adapt(name, content.removeprefix("BEGIN;").removesuffix("COMMIT;").strip())
        stages.append(f"-- {name}\n{sql}")
    return "\n\n".join([
        "-- Hosted CMS publication upgrade. Read README.md before running.",
        (PACKAGE / "preflight.sql").read_text().strip(),
        (PACKAGE / "baseline.sql").read_text().strip(),
        *stages,
        (PACKAGE / "postflight.sql").read_text().strip(),
    ]) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    destination = PACKAGE / "upgrade.sql"
    output = build()
    if args.check:
        if not destination.exists() or destination.read_text() != output:
            raise SystemExit("Hosted CMS publication SQL is stale")
        print("Hosted CMS publication SQL matches the pinned source and adaptations.")
    else:
        destination.write_text(output)
