#!/usr/bin/env python3
"""Local static Web preview with optional same-origin dialogue and offline fallback."""
import argparse,functools,http.server,json,os,pathlib
from dialogue_proxy import Engine,Handler
from speech_service import SpeechService
class PreviewHandler(Handler,http.server.SimpleHTTPRequestHandler):
 def do_GET(self):
  if self.path.startswith('/api/'):
   return Handler.do_GET(self)
  return http.server.SimpleHTTPRequestHandler.do_GET(self)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--directory',required=True);p.add_argument('--bind',default='127.0.0.1');p.add_argument('--port',type=int,default=8060);args=p.parse_args()
 os.environ.setdefault('QIN_ALLOWED_ORIGIN',f'http://127.0.0.1:{args.port},http://localhost:{args.port}')
 data=pathlib.Path(__file__).resolve().parents[2]/'data/scenarios.json';PreviewHandler.engine=Engine(json.loads(data.read_text(encoding='utf-8')),os.getenv('MINIMAX_API_KEY',''),os.getenv('QIN_DIALOGUE_MODEL','MiniMax-M3.1-Flash'))
 PreviewHandler.speech=SpeechService(os.getenv('MINIMAX_API_KEY',''))
 factory=functools.partial(PreviewHandler,directory=args.directory)
 http.server.ThreadingHTTPServer((args.bind,args.port),factory).serve_forever()
