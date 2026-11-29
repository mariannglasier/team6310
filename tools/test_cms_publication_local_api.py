#!/usr/bin/env python3
"""Protected immutable publication regressions using the owned native API.

Replaces fixtures that directly inserted published editions, erased histories,
assumed a one-persona minimum and asserted obsolete positive-income group failure.
Real native cases retain all publications and prove both modes through Day 30.
"""
from native_case_entry import run_cases

if __name__ == '__main__':
    run_cases(['staff_publication_contract','publication_races','failure_recovery','gameplay','publication_contract'])
