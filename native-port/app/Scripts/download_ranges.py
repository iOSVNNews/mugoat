"""Download exact byte ranges, then atomically publish a complete verified file."""
import concurrent.futures
import hashlib
from http.client import HTTPException
from pathlib import Path
import re
import time
import urllib.request
from urllib.error import HTTPError

CHUNK = 65536


def download(url, target: Path, expected_sha256=None, *, expected_size=None, max_bytes=None, validate=None):
    def check_size(length):
        if length <= 0 or (max_bytes is not None and length > max_bytes):
            raise ValueError('File size is outside the allowed range')
        if expected_size is not None and length != expected_size:
            raise ValueError('File size does not match the pinned size')

    def get(start, end, total=None):
        error = None
        for attempt in range(3):
            try:
                request = urllib.request.Request(url, headers={'Range': f'bytes={start}-{end}'})
                with urllib.request.urlopen(request, timeout=30) as response:
                    if response.status == 200 and start == 0 and total is None:
                        declared = response.headers.get('Content-Length')
                        if declared is not None:
                            check_size(int(declared))
                        limit = expected_size if expected_size is not None else max_bytes
                        body = response.read() if limit is None else response.read(limit + 1)
                        check_size(len(body))
                        if declared is not None and len(body) != int(declared):
                            raise ValueError('Truncated full response')
                        return body, len(body), True
                    match = re.fullmatch(r'bytes (\d+)-(\d+)/(\d+)', response.headers.get('Content-Range', ''))
                    if response.status != 206 or not match:
                        raise ValueError('Server did not return an exact byte range')
                    first, last, length = map(int, match.groups())
                    check_size(length)
                    if first != start or last != min(end, length-1) or (total is not None and total != length):
                        raise ValueError('Byte range or total size changed')
                    body = response.read(last-first+2)
                    if len(body) != last-first+1:
                        raise ValueError('Truncated byte range')
                    return body, length, False
            except HTTPError as exc:
                error = exc
                advice = exc.headers.get('Retry-After', '').strip()
                status = exc.code
                exc.close()
                if status not in {408, 429, 500, 502, 503, 504}:
                    break
                # Don't hammer an overloaded server or ignore a long retry request.
                retry = int(advice) if advice.isdecimal() and len(advice) <= 3 else None
                if advice and (retry is None or retry > 10):
                    break
                if attempt < 2: time.sleep(max(0.5 * (attempt + 1), retry or 0))
            except (OSError, ValueError, HTTPException) as exc:
                error = exc
                if attempt < 2: time.sleep(0.2 * (attempt+1))
        raise OSError(f'Download failed at byte {start}: {error}') from error

    first, total, complete = get(0, CHUNK-1)
    target.parent.mkdir(parents=True, exist_ok=True)
    partial = target.with_name(target.name+'.part')
    try:
        with partial.open('wb') as stream:
            stream.truncate(total)
            stream.write(first)
            if not complete:
                starts = range(CHUNK, total, CHUNK)
                def part(start): return start, get(start, min(start+CHUNK-1,total-1), total)[0]
                with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
                    for start, body in pool.map(part, starts):
                        stream.seek(start); stream.write(body)
        if partial.stat().st_size != total:
            raise ValueError('Downloaded file has wrong size')
        digest = hashlib.sha256()
        with partial.open('rb') as stream:
            while block := stream.read(1048576): digest.update(block)
        if expected_sha256 and digest.hexdigest() != expected_sha256:
            raise ValueError('Downloaded file does not match the pinned SHA-256')
        if validate is not None: validate(partial)
        partial.replace(target)
    finally:
        partial.unlink(missing_ok=True)
    return target
