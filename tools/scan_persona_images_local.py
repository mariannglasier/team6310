#!/usr/bin/env python3
"""Report or remove unused persona images. Defaults to the local stack, report only."""

import argparse
import json
import os
import re
import subprocess
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

LOCAL_URL = 'http://127.0.0.1:55321'
STORAGE = 'supabase_storage_team6310-phase2-verification'


def connection(hosted):
    if hosted:
        url = os.environ.get('PERSONA_CLEANUP_SUPABASE_URL', '').rstrip('/')
        key = os.environ.get('PERSONA_CLEANUP_SECRET_KEY', '').strip()
        if not re.fullmatch(r'https://[a-z0-9]+\.supabase\.co', url) or not key:
            raise RuntimeError('Set the hosted Supabase project URL and server-only key.')
        return url, key

    result = subprocess.run(
        ['docker', '--host', 'unix:///var/run/docker.sock', 'exec', STORAGE, 'printenv', 'SERVICE_KEY'],
        capture_output=True, text=True,
    )
    key = result.stdout.strip()
    if result.returncode or not key:
        raise RuntimeError('Could not read the local Storage service key. Check that the verification stack has Storage running.')
    return LOCAL_URL, key


def request(url, key, path, body, method='POST'):
    headers = {'apikey': key, 'Content-Type': 'application/json'}
    if not key.startswith('sb_secret_'):
        headers['Authorization'] = f'Bearer {key}'
    req = Request(url + path, data=json.dumps(body).encode(), headers=headers, method=method)
    try:
        with urlopen(req, timeout=30) as response:
            return json.load(response)
    except HTTPError as error:
        raise RuntimeError(f'{method} {path} failed with HTTP {error.code}.') from None
    except (URLError, TimeoutError, ValueError):
        raise RuntimeError(f'{method} {path} did not return a valid response.') from None


def run(url, key, delete):
    candidates = request(url, key, '/rest/v1/rpc/list_persona_image_cleanup', {})
    print(f'{url} | {"delete" if delete else "report only"} | {len(candidates)} candidate(s) in this batch')
    failures = 0
    for row in candidates:
        path = row['image_path']
        if not delete:
            print(f'{path} | {row["last_changed_at"] or "pending cleanup confirmation"}')
            continue

        params = {'p_image_path': path}
        try:
            claim = request(url, key, '/rest/v1/rpc/claim_persona_image_cleanup', params)
            if claim is None:
                print(f'Skipped {path} (no longer eligible or claimed)')
                continue
            if claim['object_exists']:
                request(url, key, '/storage/v1/object/persona-images', {'prefixes': [path]}, 'DELETE')
            finished = request(url, key, '/rest/v1/rpc/finish_persona_image_cleanup', {
                **params, 'p_token': claim['token'],
            })
            if not finished:
                raise RuntimeError('Storage removal could not be confirmed.')
            print(f'Confirmed removed: {path}')
        except RuntimeError as error:
            failures += 1
            print(f'Could not finish {path}: {error}')

    if failures:
        raise RuntimeError(f'{failures} cleanup operation(s) incomplete. Re-run after the ten-minute retry window.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--delete', action='store_true', help='Remove eligible images through the Storage API.')
    parser.add_argument('--hosted', action='store_true', help='Use the hosted URL and key from the environment.')
    args = parser.parse_args()
    try:
        run(*connection(args.hosted), args.delete)
    except RuntimeError as error:
        parser.exit(1, f'{error}\n')


if __name__ == '__main__':
    main()
