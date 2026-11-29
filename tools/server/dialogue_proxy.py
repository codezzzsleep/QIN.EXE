#!/usr/bin/env python3
"""Optional same-origin reply-only MiniMax proxy. No gameplay commands accepted."""
import argparse,collections,datetime,http.server,json,os,pathlib,subprocess,threading,time,uuid
from speech_service import SpeechService
LIMIT=16384
class Engine:
 def __init__(self,data,key='',model='MiniMax-M3.1-Flash'):
  self.data=data;self.key=key;self.model=model;self.lock=threading.Lock();self.clients={};self.daily=0;self.day='';self.busy=threading.BoundedSemaphore(2)
  self.drama=json.loads((pathlib.Path(__file__).resolve().parents[2]/'data/rain_audience.json').read_text(encoding='utf-8'))
  self.quota_path=os.getenv('QIN_DIALOGUE_STATE','')
  if self.quota_path:
   try:
    quota=json.loads(pathlib.Path(self.quota_path).read_text());self.day=str(quota['day']);self.daily=max(0,int(quota['daily']))
   except (OSError,ValueError,KeyError,TypeError):pass
 def prompt(self,payload):
  if not isinstance(payload,dict):raise ValueError('invalid request')
  text=payload.get('text');ctx=payload.get('context',{})
  if not isinstance(text,str) or not 1<=len(text)<=400 or not isinstance(ctx,dict):raise ValueError('invalid request')
  scene=next((s for s in self.data['scenes'] if s['id']==ctx.get('scene_id')),None)
  if not scene:raise ValueError('invalid scene')
  line=scene['opening'];actor_id=scene['actor']
  if ctx.get('beat') is not None:
   beat=self.drama['beats'].get(ctx['beat']) if isinstance(ctx['beat'],str) else None
   if scene['id']!='west' or not beat or beat['actor']!=ctx.get('actor'):raise ValueError('invalid authored speaker')
   actor_id=beat['actor'];line=beat['text']
  elif ctx.get('actor')!=actor_id:raise ValueError('invalid scene')
  actor=self.data['actors'][actor_id]
  # Use server-authored public facts only; no hidden effects/support/truth sent.
  facts=[]
  for item in ctx.get('facts',[])[:8]:
   if isinstance(item,dict):
    actual=next((v for v in scene['evidence'].values() if v['title']==item.get('title')),None)
    if actual:facts.append(actual)
  if not isinstance(ctx.get('facts',[]),list) or not isinstance(ctx.get('memories',[]),list):raise ValueError('invalid context')
  memory=[str(x)[:180] for x in ctx.get('memories',[])[:4]]
  system='你在架空秦朝叙事游戏中扮演'+actor['name']+'，身份：'+actor['office']+'。动机：'+actor['motive']+'。仅返回JSON对象{"reply":"..."}，reply为40到160字中文人物回应。只能依据给定事实与亲历记忆，未知就说无法核实。不得声称已经执行命令、增加资源、改变疆域，不得创造新证据或承诺。玩家是秦始皇；正式命令必须经游戏展诏盖玺。不要输出隐藏数值或JSON命令。直接以人物口吻对皇帝说话，可以自称臣；不要使用“据已知事实”“根据上下文”等分析报告口吻。'
  return {'model':self.model,'messages':[{'role':'system','content':system},{'role':'user','content':json.dumps({'奏报':line,'已知事实':facts,'往事':memory,'质询':text},ensure_ascii=False)}],'max_tokens':1800,'reasoning_effort':'low','temperature':0.55}
 def consume(self,client):
  with self.lock:
   day=datetime.date.today().isoformat()
   if self.day!=day:self.day=day;self.daily=0
   queue=self.clients.setdefault(client,collections.deque());now=time.monotonic()
   while queue and now-queue[0]>60:queue.popleft()
   if len(queue)>=4 or self.daily>=int(os.getenv('QIN_DIALOGUE_DAILY_LIMIT','40')):return False
   queue.append(now);self.daily+=1
   if self.quota_path:
    try:
     target=pathlib.Path(self.quota_path);tmp=target.with_suffix('.tmp');tmp.write_text(json.dumps({'day':self.day,'daily':self.daily}));os.replace(tmp,target)
    except OSError:return False
   return True
 def generate(self,payload,client):
  req=self.prompt(payload)
  if not self.key:return {'reply':'','source':'local'}
  if not self.busy.acquire(blocking=False):return {'reply':'','source':'local'}
  try:
   if not self.consume(client):return {'reply':'','source':'local'}
   call_id=uuid.uuid4().hex
   self.audit({'status':'submitting','call_id':call_id,'model':self.model,'scene':payload['context'].get('scene_id',payload['context'].get('chapter')),'input_bytes':len(json.dumps(req).encode())})
   cfg='url = "https://api.minimax.cn/v1/chat/completions"\nheader = "Authorization: Bearer '+self.key+'"\nheader = "Content-Type: application/json"\n'
   # stdin config keeps key out of argv; one POST, no retry.
   cfg+='data = '+json.dumps(json.dumps(req,ensure_ascii=False),ensure_ascii=False)+'\n'
   timeout=os.getenv('QIN_PROVIDER_TIMEOUT','11')
   p=subprocess.run(['curl','--config','-','--silent','--show-error','--connect-timeout','8','--max-time',timeout,'--request','POST'],input=cfg,text=True,encoding='utf-8',capture_output=True)
   if p.returncode or len(p.stdout)>65536:
    self.audit({'status':'transport_failure_no_retry','call_id':call_id,'return_code':p.returncode});return {'reply':'','source':'local'}
   data=json.loads(p.stdout);content=data['choices'][0]['message']['content'];reply=self.validate(content)
   self.audit({'status':'accepted_reply' if reply else 'invalid_reply_fallback','call_id':call_id,'usage':data.get('usage'),'provider_id':data.get('id')})
   return {'reply':reply,'source':'model' if reply else 'local'}
  except (ValueError,KeyError,TypeError,IndexError):
   self.audit({'status':'invalid_provider_response_fallback'});return {'reply':'','source':'local'}
  finally:self.busy.release()
 def audit(self,entry):
  target=os.getenv('QIN_DIALOGUE_LEDGER','')
  if target:
   with self.lock:
    with open(target,'a',encoding='utf-8') as f:f.write(json.dumps({'time':datetime.datetime.now(datetime.timezone.utc).isoformat(),**entry},ensure_ascii=False)+'\n')
 @staticmethod
 def validate(content):
  if not isinstance(content,str) or len(content)>4096:return ''
  try:
   data=json.loads(content)
   if not isinstance(data,dict) or set(data)!={'reply'}:return ''
   value=data['reply']
   return value.strip() if isinstance(value,str) and 0<len(value.strip())<=600 else ''
  except (ValueError,TypeError):return ''
class Handler(http.server.BaseHTTPRequestHandler):
 engine=None
 speech=None
 def log_message(self,*_args):pass
 def respond(self,status,body):
  raw=json.dumps(body,ensure_ascii=False).encode();self.send_response(status);self.send_header('Content-Type','application/json; charset=utf-8');self.send_header('Content-Length',str(len(raw)));self.send_header('Cache-Control','no-store');self.end_headers();self.wfile.write(raw)
 def do_GET(self):
  self.respond(200,{'status':'ok','configured':bool(self.engine.key)}) if self.path=='/api/health' else self.respond(404,{})
 def do_POST(self):
  if self.path not in ['/api/dialogue','/api/speech']:return self.respond(404,{})
  try:
   size=int(self.headers.get('Content-Length','0'))
   if not 0<size<=LIMIT:return self.respond(413,{'reply':''})
   allowed=os.getenv('QIN_ALLOWED_ORIGIN','https://qin-45-76-97-190.sslip.io')
   origin=self.headers.get('Origin','')
   if origin and origin not in allowed.split(','):return self.respond(403,{'reply':''})
   payload=json.loads(self.rfile.read(size));client=self.headers.get('X-Forwarded-For',self.client_address[0]).split(',')[0]
   if self.path=='/api/speech':
    audio=self.speech.synthesize(payload,client) if self.speech else None
    if not audio:
     self.send_response(204);self.send_header('Cache-Control','no-store');self.end_headers();return
    self.send_response(200);self.send_header('Content-Type','audio/mpeg');self.send_header('Content-Length',str(len(audio)));self.send_header('Cache-Control','private, max-age=86400');self.end_headers();self.wfile.write(audio)
   else:self.respond(200,self.engine.generate(payload,client))
  except (ValueError,TypeError):self.respond(400,{'reply':''})
  except (BrokenPipeError,ConnectionResetError):pass
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--data',default=str(pathlib.Path(__file__).resolve().parents[2]/'data/scenarios.json'));p.add_argument('--port',type=int,default=8064);args=p.parse_args()
 Handler.engine=Engine(json.loads(pathlib.Path(args.data).read_text(encoding='utf-8')),os.getenv('MINIMAX_API_KEY',''),os.getenv('QIN_DIALOGUE_MODEL','MiniMax-M3.1-Flash'))
 Handler.speech=SpeechService(os.getenv('MINIMAX_API_KEY',''))
 http.server.ThreadingHTTPServer(('127.0.0.1',args.port),Handler).serve_forever()
