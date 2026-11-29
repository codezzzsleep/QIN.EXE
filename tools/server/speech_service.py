"""Bounded MiniMax speech endpoint with persistent successful/uncertain-job cache."""
import collections,datetime,hashlib,json,os,pathlib,subprocess,threading,time,uuid
VOICES={
 'zhao':{'voice_id':'Chinese (Mandarin)_Unrestrained_Young_Man','speed':1.02,'pitch':-1,'vol':1,'emotion':'calm'},
 'meng':{'voice_id':'Chinese (Mandarin)_Reliable_Executive','speed':0.96,'pitch':-2,'vol':1,'emotion':'calm'},
 'yan':{'voice_id':'Chinese (Mandarin)_Gentleman','speed':1.02,'pitch':0,'vol':1,'emotion':'calm'},
 'terminal':{'voice_id':'Chinese (Mandarin)_News_Anchor','speed':0.99,'pitch':-1,'vol':1,'emotion':'calm'}}
MODEL='speech-2.8-turbo'
class SpeechService:
 def __init__(self,key='',cache_dir=None):
  self.key=key;self.cache=pathlib.Path(cache_dir or os.getenv('QIN_SPEECH_CACHE','/tmp/qin-speech-cache'));self.lock=threading.Lock();self.busy=threading.BoundedSemaphore(1);self.clients={};self.day='';self.characters=0
  if self.key:self.cache.mkdir(parents=True,exist_ok=True)
  quota=self.cache/'quota.json'
  if quota.exists():
   try:d=json.loads(quota.read_text());self.day=d['day'];self.characters=int(d['characters'])
   except (OSError,ValueError,KeyError,TypeError):pass
 @staticmethod
 def validate(payload):
  if not isinstance(payload,dict) or set(payload)!={'actor','text'}:raise ValueError('invalid speech request')
  actor,text=payload['actor'],payload['text']
  if actor not in VOICES or not isinstance(text,str) or not 1<=len(text)<=600:raise ValueError('invalid voice or text')
  return actor,text
 @staticmethod
 def content_key(actor,text):return hashlib.sha256((actor+'\n'+text).encode()).hexdigest()
 def consume(self,client,length):
  with self.lock:
   day=datetime.date.today().isoformat()
   if self.day!=day:self.day=day;self.characters=0
   q=self.clients.setdefault(client,collections.deque());now=time.monotonic()
   while q and now-q[0]>60:q.popleft()
   if len(q)>=4 or self.characters+length>int(os.getenv('QIN_SPEECH_DAILY_CHARACTERS','4000')):return False
   q.append(now);self.characters+=length
   tmp=self.cache/'quota.tmp';tmp.write_text(json.dumps({'day':self.day,'characters':self.characters}));os.replace(tmp,self.cache/'quota.json');return True
 def synthesize(self,payload,client):
  actor,text=self.validate(payload);key=self.content_key(actor,text);audio=self.cache/(key+'.mp3');job=self.cache/(key+'.json')
  if audio.exists():return audio.read_bytes()
  # Recorded jobs without complete audio may have been charged; never resubmit.
  if not self.key or job.exists() or not self.busy.acquire(blocking=False):return None
  try:
   if job.exists() or not self.consume(client,len(text)):return None
   request={'model':MODEL,'text':text,'stream':False,'voice_setting':VOICES[actor],'audio_setting':{'sample_rate':32000,'bitrate':128000,'format':'mp3','channel':1},'language_boost':'Chinese','text_normalization_mode':'basic','output_format':'url'}
   record={'id':uuid.uuid4().hex,'started_at':datetime.datetime.now(datetime.timezone.utc).isoformat(),'status':'submitting','actor':actor,'model':MODEL,'voice':VOICES[actor]['voice_id'],'text_sha256':hashlib.sha256(text.encode()).hexdigest(),'characters':len(text),'post_attempts':1};job.write_text(json.dumps(record,ensure_ascii=False,indent=2),encoding='utf-8')
   cfg='url = "https://api.minimax.cn/v1/t2a_v2"\nheader = "Authorization: Bearer '+self.key+'"\nheader = "Content-Type: application/json"\ndata = '+json.dumps(json.dumps(request,ensure_ascii=False),ensure_ascii=False)+'\n'
   response=subprocess.run(['curl','--config','-','--silent','--show-error','--connect-timeout','8','--max-time','18','--request','POST'],input=cfg,text=True,encoding='utf-8',capture_output=True)
   if response.returncode or len(response.stdout)>5*1024*1024:
    record.update(status='transport_failed_no_retry',return_code=response.returncode);job.write_text(json.dumps(record,indent=2));return None
   data=json.loads(response.stdout)
   if data.get('base_resp',{}).get('status_code')!=0:
    record.update(status='provider_rejected',provider_status=data.get('base_resp'));job.write_text(json.dumps(record,indent=2));return None
   value=data['data']['audio']
   if value.startswith('https://'):
    download=subprocess.run(['curl','--config','-','--silent','--show-error','--fail','--location','--connect-timeout','4','--max-time','8'],input=('url = '+json.dumps(value)+'\n').encode(),capture_output=True)
    if download.returncode:
     record.update(status='generated_download_failed_no_resubmit',trace_id=data.get('trace_id'),extra_info=data.get('extra_info'));job.write_text(json.dumps(record,indent=2));return None
    raw=download.stdout
   else:raw=bytes.fromhex(value)
   if not 256<len(raw)<2*1024*1024:raise ValueError('invalid audio response')
   tmp=self.cache/(key+'.part');tmp.write_bytes(raw);os.replace(tmp,audio);record.update(status='complete',trace_id=data.get('trace_id'),extra_info=data.get('extra_info'),sha256=hashlib.sha256(raw).hexdigest());job.write_text(json.dumps(record,ensure_ascii=False,indent=2),encoding='utf-8');return raw
  except (ValueError,TypeError,KeyError,OSError):
   if job.exists():
    record.update(status='invalid_response_no_retry');job.write_text(json.dumps(record,indent=2))
   return None
  finally:self.busy.release()
