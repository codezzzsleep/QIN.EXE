"""Speech quota/cache/protocol checks, with no paid calls."""
import importlib.util,json,os,pathlib,sys,tempfile,unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools/server'))
from speech_service import SpeechService
class SpeechTests(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory();self.cache=pathlib.Path(self.temp.name);self.service=SpeechService('controlled-test-key',self.cache);self.payload={'actor':'zhao','text':'臣愿核对粮道。'}
 def tearDown(self):self.temp.cleanup()
 def test_validation(self):
  for data in [{},[],{'actor':'other','text':'hello'},{'actor':'zhao','text':''},{'actor':'zhao','text':'a'*601},{'actor':'zhao','text':'valid','action':'conquer'}]:
   with self.assertRaises(ValueError):self.service.validate(data)
 def test_no_key_never_attempts_provider(self):
  service=SpeechService('',self.cache)
  with patch('speech_service.subprocess.run',side_effect=AssertionError('network')):self.assertIsNone(service.synthesize(self.payload,'fixture'))
 def test_cached_clip_reused_without_key_or_payment(self):
  raw=b'ID3'+b'0'*500;key=self.service.content_key('zhao',self.payload['text']);(self.cache/(key+'.mp3')).write_bytes(raw)
  with patch('speech_service.subprocess.run',side_effect=AssertionError('network')):self.assertEqual(self.service.synthesize(self.payload,'fixture'),raw)
 def test_incomplete_paid_job_is_not_resubmitted(self):
  key=self.service.content_key('zhao',self.payload['text']);(self.cache/(key+'.json')).write_text('{"status":"submitting"}')
  with patch('speech_service.subprocess.run',side_effect=AssertionError('network')):self.assertIsNone(self.service.synthesize(self.payload,'fixture'))
 def test_overspend_prevented_and_quota_persists(self):
  with patch.dict(os.environ,{'QIN_SPEECH_DAILY_CHARACTERS':'12'}):
   self.assertTrue(self.service.consume('fixture',10));self.assertFalse(self.service.consume('fixture',3));restored=SpeechService('controlled-test-key',self.cache);self.assertFalse(restored.consume('new-client',3))
 def test_invalid_provider_audio_records_failure_once(self):
  result=type('Result',(),{'returncode':0,'stdout':json.dumps({'base_resp':{'status_code':0},'data':{'audio':'not-hex'}})})()
  with patch('speech_service.subprocess.run',return_value=result) as call:
   self.assertIsNone(self.service.synthesize(self.payload,'fixture'));self.assertIsNone(self.service.synthesize(self.payload,'fixture'));self.assertEqual(call.call_count,1)
 def test_success_download_cached(self):
  raw=b'ID3'+b'0'*500;result=type('Result',(),{'returncode':0,'stdout':json.dumps({'base_resp':{'status_code':0},'data':{'audio':raw.hex()},'trace_id':'controlled-fixture'})})()
  with patch('speech_service.subprocess.run',return_value=result) as call:
   self.assertEqual(self.service.synthesize(self.payload,'fixture'),raw);self.assertEqual(self.service.synthesize(self.payload,'fixture'),raw);self.assertEqual(call.call_count,1)
 def test_url_audio_downloaded_once_and_cached(self):
  raw=b'ID3'+b'0'*500
  response=type('Result',(),{'returncode':0,'stdout':json.dumps({'base_resp':{'status_code':0},'data':{'audio':'https://audio.example/controlled.mp3'},'trace_id':'controlled-fixture'})})()
  download=type('Result',(),{'returncode':0,'stdout':raw})()
  with patch('speech_service.subprocess.run',side_effect=[response,download]) as call:
   self.assertEqual(self.service.synthesize(self.payload,'fixture'),raw);self.assertEqual(self.service.synthesize(self.payload,'fixture'),raw);self.assertEqual(call.call_count,2)
 def test_failed_url_download_never_resubmits_paid_post(self):
  response=type('Result',(),{'returncode':0,'stdout':json.dumps({'base_resp':{'status_code':0},'data':{'audio':'https://audio.example/controlled.mp3'}})})()
  download=type('Result',(),{'returncode':28,'stdout':b''})()
  with patch('speech_service.subprocess.run',side_effect=[response,download]) as call:
   self.assertIsNone(self.service.synthesize(self.payload,'fixture'));self.assertIsNone(self.service.synthesize(self.payload,'fixture'));self.assertEqual(call.call_count,2)
 def test_failed_transport_never_retries(self):
  result=type('Result',(),{'returncode':28,'stdout':''})()
  with patch('speech_service.subprocess.run',return_value=result) as call:
   self.assertIsNone(self.service.synthesize(self.payload,'fixture'));self.assertIsNone(self.service.synthesize(self.payload,'fixture'));self.assertEqual(call.call_count,1)
if __name__=='__main__':unittest.main()
