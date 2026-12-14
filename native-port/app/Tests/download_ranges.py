import hashlib
import importlib.util
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import tempfile
import threading
import unittest

spec = importlib.util.spec_from_file_location('range_downloader', Path(__file__).resolve().parents[1]/'Scripts/download_ranges.py')
downloader = importlib.util.module_from_spec(spec); spec.loader.exec_module(downloader)
DATA = bytes(range(256))*1537
ATTEMPTS = {}

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_GET(self):
        if self.path in {'/gone', '/busy'}:
            key = (self.path, 0)
            ATTEMPTS[key] = ATTEMPTS.get(key, 0) + 1
            self.send_response(403 if self.path == '/gone' else 503)
            if self.path == '/busy': self.send_header('Retry-After', '60')
            self.end_headers()
            return
        if self.path in {'/full', '/invalid-json'}:
            body = DATA if self.path == '/full' else b'not JSON'
            self.send_response(200)
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            try: self.wfile.write(body)
            except (BrokenPipeError, ConnectionResetError): pass
            return
        first,last = map(int,self.headers['Range'].removeprefix('bytes=').split('-'))
        last=min(last,len(DATA)-1)
        if self.path=='/wrong': first += 1
        self.send_response(206)
        self.send_header('Content-Range',f'bytes {first}-{last}/{len(DATA)}')
        self.send_header('Content-Length',str(last-first+1));self.end_headers()
        key=(self.path,first); ATTEMPTS[key]=ATTEMPTS.get(key,0)+1
        if self.path=='/retry' and first==65536 and ATTEMPTS[key]==1:
            self.wfile.write(DATA[first:first+100]);self.close_connection=True
        else:self.wfile.write(DATA[first:last+1])

class Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server=ThreadingHTTPServer(('127.0.0.1',0),Handler)
        cls.thread=threading.Thread(target=cls.server.serve_forever,daemon=True);cls.thread.start()
        cls.url=f'http://127.0.0.1:{cls.server.server_port}'
    @classmethod
    def tearDownClass(cls): cls.server.shutdown();cls.server.server_close();cls.thread.join()
    def test_truncation_retries_and_preserves_all_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            target=Path(temp)/'data'
            downloader.download(self.url+'/retry',target,hashlib.sha256(DATA).hexdigest())
            self.assertEqual(target.read_bytes(),DATA)
            self.assertEqual(ATTEMPTS[('/retry',65536)],2)
    def test_wrong_range_or_hash_never_replaces_existing_file(self):
        with tempfile.TemporaryDirectory() as temp:
            target=Path(temp)/'data';target.write_bytes(b'original')
            for path,digest in [('/wrong',None),('/hash','0'*64)]:
                with self.assertRaises((OSError,ValueError)):downloader.download(self.url+path,target,digest)
                self.assertEqual(target.read_bytes(),b'original')
                self.assertFalse(target.with_name('data.part').exists())

    def test_expected_size_and_max_bytes_apply_to_full_and_ranged_files(self):
        with tempfile.TemporaryDirectory() as temp:
            for name in ('/full', '/range'):
                with self.subTest(name=name):
                    target=Path(temp)/'data'; target.write_bytes(b'original')
                    with self.assertRaisesRegex(OSError, 'size'):
                        downloader.download(self.url+name, target, expected_size=len(DATA)-1)
                    with self.assertRaisesRegex(OSError, 'size'):
                        downloader.download(self.url+name, target, max_bytes=len(DATA)-1)
                    self.assertEqual(target.read_bytes(), b'original')
                    downloader.download(self.url+name, target, hashlib.sha256(DATA).hexdigest(), expected_size=len(DATA))
                    self.assertEqual(target.read_bytes(), DATA)

    def test_permanent_and_busy_responses_do_not_hammer_the_server(self):
        with tempfile.TemporaryDirectory() as temp:
            for name, code in [('/gone',403),('/busy',503)]:
                with self.subTest(name=name):
                    with self.assertRaisesRegex(OSError, str(code)):
                        downloader.download(self.url+name, Path(temp)/'data', max_bytes=100)
                    self.assertEqual(ATTEMPTS[(name,0)], 1)

    def test_invalid_manifest_does_not_replace_a_previous_copy(self):
        import json
        with tempfile.TemporaryDirectory() as temp:
            target=Path(temp)/'manifest.json'; target.write_bytes(b'{}')
            with self.assertRaises(json.JSONDecodeError):
                downloader.download(self.url+'/invalid-json', target, max_bytes=50,
                                    validate=lambda candidate: json.loads(candidate.read_text()))
            self.assertEqual(target.read_bytes(), b'{}')
            self.assertFalse(target.with_name('manifest.json.part').exists())

if __name__=='__main__':unittest.main()
