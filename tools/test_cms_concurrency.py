#!/usr/bin/env python3
"""Real concurrent HTTP sessions in the owned native fixture; never legacy inserts."""
from native_case_entry import run_cases

if __name__ == '__main__':
    run_cases(['concurrency','publication_races','failure_recovery'])
