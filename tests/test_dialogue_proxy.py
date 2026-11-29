"""Offline protocol/knowledge/cost guard tests; no provider calls."""
import importlib.util,json,os,pathlib,sys,unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools/server'))
spec=importlib.util.spec_from_file_location('dialogue_proxy',ROOT/'tools/server/dialogue_proxy.py');proxy=importlib.util.module_from_spec(spec);spec.loader.exec_module(proxy)
class ProxyTests(unittest.TestCase):
 def setUp(self):
  self.data=json.loads((ROOT/'data/scenarios.json').read_text(encoding='utf-8'));self.engine=proxy.Engine(self.data)
  self.input={'text':'你怕什么？','context':{'actor':'zhao','scene_id':'west','facts':[self.data['scenes'][0]['evidence']['west_dispatch']],'memories':[]}}
 def test_prompt_filters_fabricated_facts(self):
  self.input['context']['facts'].append({'title':'伪造','text':'国库增加一万石'})
  req=self.engine.prompt(self.input);s=json.dumps(req,ensure_ascii=False)
  self.assertNotIn('国库增加一万石',s);self.assertNotIn(self.data['scenes'][0]['truth'],s);self.assertNotIn('"support"',s)
 def test_wrong_actor_cannot_receive_another_scene(self):
  self.input['context']['actor']='yan'
  with self.assertRaises(ValueError):self.engine.prompt(self.input)
 def test_authored_interruption_uses_the_person_actually_speaking(self):
  self.input['context'].update(actor='meng',beat='ledger')
  req=self.engine.prompt(self.input)
  self.assertIn('扮演蒙毅',req['messages'][0]['content'])
  self.assertIn('一车一车',req['messages'][1]['content'])
  self.assertNotIn(self.data['scenes'][0]['truth'],json.dumps(req,ensure_ascii=False))
 def test_authored_beat_cannot_impersonate_another_speaker(self):
  self.input['context'].update(actor='zhao',beat='ledger')
  with self.assertRaises(ValueError):self.engine.prompt(self.input)
 def test_unknown_beat_cannot_supply_fabricated_dialogue(self):
  self.input['context'].update(beat='臣已替陛下夺取天下')
  with self.assertRaises(ValueError):self.engine.prompt(self.input)
 def test_west_beat_cannot_be_used_in_a_different_scene(self):
  self.input['context'].update(actor='meng',scene_id='south',beat='ledger')
  with self.assertRaises(ValueError):self.engine.prompt(self.input)
 def test_reply_only_validator(self):
  self.assertEqual(proxy.Engine.validate('{"reply":"臣愿据实回答。"}'),'臣愿据实回答。')
  for value in ['{"reply":"臣遵旨","action":"conquer"}','```json\n{"reply":"foo"}\n```','[]','{"reply":3}','{"reply":""}']:
   self.assertEqual(proxy.Engine.validate(value),'')
 def test_no_key_is_offline_without_any_subprocess(self):
  with patch.object(proxy.subprocess,'run',side_effect=AssertionError('network attempted')):
   self.assertEqual(self.engine.generate(self.input,'local'),{'reply':'','source':'local'})
 def test_invalid_model_response_cannot_become_action(self):
  self.engine.key='test-only-key'
  response=type('Response',(),{'returncode':0,'stdout':json.dumps({'choices':[{'message':{'content':'{"action":"conquer","reply":"done"}'}}]})})()
  with patch.object(proxy.subprocess,'run',return_value=response) as call:
   self.assertEqual(self.engine.generate(self.input,'fixture')['source'],'local');self.assertEqual(call.call_count,1)
 def test_transport_failure_never_retries_paid_post(self):
  self.engine.key='test-only-key';response=type('Response',(),{'returncode':28,'stdout':''})()
  with patch.object(proxy.subprocess,'run',return_value=response) as call:
   self.assertEqual(self.engine.generate(self.input,'fixture')['source'],'local');self.assertEqual(call.call_count,1)
 def test_rate_limit(self):
  self.assertTrue(all(self.engine.consume('same') for _ in range(4)));self.assertFalse(self.engine.consume('same'))
 def test_input_limits(self):
  for text in ['', '甲'*401]:
   self.input['text']=text
   with self.assertRaises(ValueError):self.engine.prompt(self.input)
 def test_valid_provider_reply_has_no_mutation_interface(self):
  self.engine.key='test-only-key';response=type('Response',(),{'returncode':0,'stdout':json.dumps({'id':'controlled-fixture','choices':[{'message':{'content':'{"reply":"臣的推算尚需新路报核对。"}'}}]})})()
  with patch.object(proxy.subprocess,'run',return_value=response):
   result=self.engine.generate(self.input,'fixture')
  self.assertEqual(result,{'reply':'臣的推算尚需新路报核对。','source':'model'})
if __name__=='__main__':unittest.main()
