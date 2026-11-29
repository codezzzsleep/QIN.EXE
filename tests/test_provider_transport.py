"""Exercise real curl against loopback; never contact a paid provider."""
import http.server
import json
import pathlib
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest.mock import patch

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools/server'))
from dialogue_proxy import Engine
from speech_service import SpeechService

REAL_RUN = subprocess.run


class TransportTests(unittest.TestCase):
    def setUp(self):
        self.requests = []
        requests = self.requests
        self.raw = b'ID3' + b'0' * 500
        raw = self.raw

        class Capture(http.server.BaseHTTPRequestHandler):
            def log_message(self, *_args):
                pass

            def do_POST(self):
                body = self.rfile.read(int(self.headers['Content-Length']))
                requests.append(json.loads(body))
                if self.path.endswith('t2a_v2'):
                    result = {'base_resp': {'status_code': 0}, 'data': {'audio': raw.hex()}}
                else:
                    result = {'choices': [{'message': {'content': '{"reply":"臣愿据实回答。"}'}}]}
                encoded = json.dumps(result).encode()
                self.send_response(200)
                self.send_header('Content-Length', str(len(encoded)))
                self.end_headers()
                self.wfile.write(encoded)

        self.server = http.server.HTTPServer(('127.0.0.1', 0), Capture)
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.temp = tempfile.TemporaryDirectory()
        self.words = '陛下，请核对“粮\\路”。\n第二句：🐎'

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()
        self.temp.cleanup()

    def loopback(self, command, **kwargs):
        # Use actual curl config parsing, including its backslash semantics.
        kwargs['input'] = kwargs['input'].replace(
            'https://api.minimax.cn', f'http://127.0.0.1:{self.server.server_port}')
        return REAL_RUN(command, **kwargs)

    def test_speech_preserves_chinese_quotes_newline_and_emoji(self):
        service = SpeechService('controlled-test-key', self.temp.name)
        with patch('speech_service.subprocess.run', side_effect=self.loopback):
            self.assertEqual(service.synthesize({'actor': 'zhao', 'text': self.words}, 'loopback'), self.raw)
        self.assertEqual(self.requests[0]['text'], self.words)

    def test_dialogue_preserves_chinese_prompt_and_user_words(self):
        data = json.loads((ROOT / 'data/scenarios.json').read_text(encoding='utf-8'))
        engine = Engine(data, 'controlled-test-key')
        payload = {'text': self.words, 'context': {'actor': 'zhao', 'scene_id': 'west', 'facts': [], 'memories': []}}
        expected = engine.prompt(payload)
        with patch('dialogue_proxy.subprocess.run', side_effect=self.loopback):
            self.assertEqual(engine.generate(payload, 'loopback')['source'], 'model')
        self.assertEqual(self.requests[0], expected)


if __name__ == '__main__':
    unittest.main()
