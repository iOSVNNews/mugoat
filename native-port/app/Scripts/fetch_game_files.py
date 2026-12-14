#!/usr/bin/env python3
"""Download the game files the build needs from YOUR OWN server.

The build needs the engine (b/8b0b5899ed/game.wasm), the file list
(data/manifest.json) and the shaders (b/8b0b5899ed/shaders: index.json and
18 shader packs, about 75 MB), which are precompiled into the app for Metal.
Everything else streams to the phone while you play. Nothing is downloaded
from anywhere except the server you give.
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path
from urllib.parse import urlsplit
from urllib.error import HTTPError
from download_ranges import download

ENGINE = 'b/8b0b5899ed/game.wasm'
ENGINE_SHA256 = '11ca8d2c04c5e843d18ff4aea4899d72c86973c6b031df334e67c446b2ae83e0'
SHADERS = 'b/8b0b5899ed/shaders'
SHADER_INDEX_SHA256 = '11c331895051b30126980ef666bd8935314ab400348b17c56ef8fe8983f50ee0'

ENGINE_SIZE = 63_201_802
MAX_MANIFEST = 32 << 20
MAX_SHADER_INDEX = 8 << 20
MAX_SHADER_PACK = 128 << 20

def sha256(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        while block := stream.read(1 << 20):
            digest.update(block)
    return digest.hexdigest()

def validate_manifest(path):
    if not isinstance(json.loads(path.read_text(encoding='utf-8-sig')), (dict, list)):
        raise ValueError('Game manifest is not a JSON object or array')

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--server', required=True, help='authorized base URL of a game-file mirror')
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--part', choices=('engine', 'assets', 'all'), default='all')
    parser.add_argument('--require-https', action='store_true')
    args = parser.parse_args()
    server = args.server.rstrip('/')
    url = urlsplit(server)
    if (url.scheme not in ({'https'} if args.require_https else {'http', 'https'})
            or not url.hostname or url.username is not None or url.password is not None
            or url.query or url.fragment):
        parser.error('Use a mirror base URL without credentials, query or fragment (HTTPS in CI).')

    def fetch(relative, expected_hash=None, **options):
        print(f'Fetching {relative} from {url.hostname}', flush=True)
        try:
            return download(f'{server}/{relative}', args.out / relative, expected_hash, **options)
        except (OSError, ValueError) as error:
            if isinstance(error.__cause__, HTTPError):
                code = error.__cause__.code
                raise SystemExit(f'Mirror request failed for {relative}: HTTP {code}. No file was replaced.') from None
            raise SystemExit(f'Could not prepare {relative}: {error}') from None

    engine = args.out / ENGINE
    if args.part in ('engine', 'all'):
        if not (engine.is_file() and engine.stat().st_size == ENGINE_SIZE and sha256(engine) == ENGINE_SHA256):
            fetch(ENGINE, ENGINE_SHA256, expected_size=ENGINE_SIZE)
        print('Pinned engine verified.', flush=True)
    if args.part not in ('assets', 'all'):
        return
    fetch('data/manifest.json', max_bytes=MAX_MANIFEST, validate=validate_manifest)
    index = fetch(SHADERS + '/index.json', SHADER_INDEX_SHA256, max_bytes=MAX_SHADER_INDEX)
    for pack in json.loads(index.read_text())['_packs']:
        filename, size = pack['file'], pack['bytes']
        if (not isinstance(filename, str) or Path(filename).name != filename
                or filename in {'.', '..', ''} or not isinstance(size, int) or not (0 < size <= MAX_SHADER_PACK)):
            raise SystemExit('Pinned shader index has an invalid pack entry.')
        target = args.out / SHADERS / filename
        if not target.is_file() or target.stat().st_size != size:
            fetch(SHADERS + '/' + filename, expected_size=size)
    print('Game manifest and shader packs verified.', flush=True)

if __name__ == '__main__':
    main()
