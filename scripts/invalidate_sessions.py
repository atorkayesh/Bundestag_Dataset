"""Invalidate named sessions so b_01/b_02 re-process only those.

A full re-clean is ~3.5 hours; re-cleaning only the sessions a change actually
touches is minutes. b_01 skips a session when its _cleaned.txt exists OR when
the output path is listed in cleaning.log, and b_02 does the same with
_speakers.json and speakers.log — so both have to go for a session to be
redone, and nothing else may be disturbed.

Usage:
    python scripts/invalidate_sessions.py <session-list.txt> [--apply]

The list holds one session stem per line, e.g. WP20_Session084. Without
--apply it only reports, because deleting the wrong rows here would silently
re-clean the wrong quarter of the corpus. Both logs are copied to
*.log.bak-<timestamp> before being rewritten.
"""
import datetime as dt
import pathlib
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PRE = ROOT / "data" / "preprocessed"
STAGES = [
    ("b_01", "cleaning.log", "_cleaned.txt"),
    ("b_02", "speakers.log", "_speakers.json"),
]


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    listing = pathlib.Path(sys.argv[1])
    apply = "--apply" in sys.argv[2:]
    if not listing.exists():
        print(f"ERROR: session list not found: {listing}")
        return 1

    if not apply:
        return _run(listing, apply)

    # A second copy running concurrently would delete files the first has
    # already scanned and clobber its log rewrite, and the two b_01 runs that
    # follow would then race on the same outputs. It happened once; refuse.
    lock = PRE / ".invalidate.lock"
    try:
        lock.touch(exist_ok=False)
    except FileExistsError:
        print(f"ERROR: {lock} exists - another invalidation is running (or "
              f"crashed). Check, then delete the lock to proceed.")
        return 1
    try:
        return _run(listing, apply)
    finally:
        lock.unlink(missing_ok=True)


def _run(listing: pathlib.Path, apply: bool) -> int:
    wanted = {ln.strip() for ln in listing.read_text(encoding="utf-8").splitlines()
              if ln.strip() and not ln.startswith("#")}
    print(f"{len(wanted):,} sessions listed in {listing.name}")
    if not wanted:
        return 1

    # Locate each session's files once, so a stem that matches nothing is
    # reported rather than silently ignored.
    found = {}
    for stem in sorted(wanted):
        hits = list(PRE.rglob(f"{stem}.txt"))
        if hits:
            found[stem] = hits[0].parent
    missing = sorted(wanted - set(found))
    if missing:
        print(f"  !! {len(missing)} not found under {PRE}: {missing[:5]}")

    total_files = total_lines = 0
    for stage, logname, suffix in STAGES:
        log = PRE / logname
        outs = [found[s] / f"{s}{suffix}" for s in found]
        present = [p for p in outs if p.exists()]
        keep, drop = [], 0
        if log.exists():
            for line in log.read_text(encoding="utf-8").splitlines():
                stem = pathlib.Path(line.strip()).name
                if stem and any(stem == p.name for p in outs):
                    drop += 1
                else:
                    keep.append(line)
        print(f"\n{stage}: {logname}")
        print(f"  {suffix} files to delete : {len(present):,} of {len(outs):,}")
        print(f"  log lines to remove     : {drop:,}"
              f"  (log keeps {len(keep):,})")
        total_files += len(present)
        total_lines += drop

        if apply:
            if log.exists():
                stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
                backup = log.with_suffix(log.suffix + f".bak-{stamp}")
                shutil.copy2(log, backup)
                log.write_text("\n".join(keep) + ("\n" if keep else ""),
                               encoding="utf-8")
                print(f"  backed up to {backup.name}, rewrote {logname}")
            # missing_ok: two copies of this script running at once would
            # otherwise crash here, the second one unlinking what the first
            # already removed - and it would crash *after* rewriting the log,
            # leaving the stages inconsistent.
            for p in present:
                p.unlink(missing_ok=True)
            print(f"  deleted {len(present):,} {suffix} file(s)")

    if apply:
        print(f"\nDone. {total_files:,} output files and {total_lines:,} log "
              f"lines removed. b_01 and b_02 will now redo exactly these "
              f"sessions and skip the rest.")
    else:
        print(f"\nDRY RUN — nothing changed. {total_files:,} files and "
              f"{total_lines:,} log lines would be removed. Re-run with "
              f"--apply to do it.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
