"""Server-side actor and authored-fact checks, no provider calls."""
import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools/server'))
from seven_dialogue_proxy import SevenEngine


class SevenDialogueTests(unittest.TestCase):
    def setUp(self):
        self.data = json.loads((ROOT / 'data/seven_campaign.json').read_text())
        self.engine = SevenEngine(self.data)
        self.payload = {'text': '你为何如此确定？', 'context': {'campaign': 'seven', 'chapter': 'west',
                        'actor': 'zhao', 'evidence': ['receipt'], 'companion': '', 'reversal': False}}

    def test_authoritative_facts_and_identity(self):
        prompt = self.engine.prompt(self.payload)
        self.assertIn('扮演赵明', prompt['messages'][0]['content'])
        self.assertIn('一百三十二', prompt['messages'][1]['content'])
        self.assertNotIn('西域商道密图', prompt['messages'][1]['content'])
        self.assertNotIn('support', json.dumps(prompt))

    def test_unknown_campaign_chapter_actor_or_proof_rejected(self):
        for key, value in [('campaign', 'old'), ('chapter', 'invented'), ('actor', 'roman'), ('evidence', ['made-up'])]:
            original = self.payload['context'][key]
            self.payload['context'][key] = value
            with self.assertRaises(ValueError):
                self.engine.prompt(self.payload)
            self.payload['context'][key] = original

    def test_adviser_requires_a_matching_selected_identity(self):
        self.payload['context'].update(chapter='markets', actor='zhangqian', evidence=['ports'])
        with self.assertRaises(ValueError):
            self.engine.prompt(self.payload)
        self.payload['context']['companion'] = 'zhangqian'
        self.assertIn('张骞', self.engine.prompt(self.payload)['messages'][0]['content'])

    def test_reversal_is_not_assumed_before_actual_confrontation(self):
        early = self.engine.prompt(self.payload)['messages'][1]['content']
        self.payload['context']['reversal'] = True
        after = self.engine.prompt(self.payload)['messages'][1]['content']
        self.assertNotIn('臣知罪', early)
        self.assertIn('臣知罪', after)

    def test_unheard_later_questions_do_not_spoil_the_reversal(self):
        later = next(q for q in self.data['chapters'][0]['questions'] if q['id'] == 'road')
        prompt = self.engine.prompt(self.payload)['messages'][1]['content']
        self.assertNotIn(later['text'], prompt)
        self.assertNotIn('旧图', json.dumps(self.engine.prompt(self.payload), ensure_ascii=False))
        self.payload['context']['asked'] = ['road']
        self.assertNotIn(later['text'], self.engine.prompt(self.payload)['messages'][1]['content'])
        self.payload['context']['reversal'] = True
        self.assertIn(later['text'], self.engine.prompt(self.payload)['messages'][1]['content'])

    def test_unknown_heard_question_rejected(self):
        self.payload['context']['asked'] = ['not-actually-authored']
        with self.assertRaises(ValueError):
            self.engine.prompt(self.payload)

    def test_no_key_uses_original_local_reply_protocol(self):
        self.assertEqual(self.engine.generate(self.payload, 'offline'), {'reply': '', 'source': 'local'})

    def test_character_can_remember_only_an_actual_encounter(self):
        self.payload['context'].update(reversal=True, encounters=[{
            'chapter': 'west', 'actor': 'zhao', 'approach': 'private'}])
        prompt = self.engine.prompt(self.payload)['messages'][1]['content']
        self.assertIn('留出亲口交代实情的余地', prompt)
        self.payload['context']['actor'] = 'meng'
        self.assertNotIn('留出亲口交代实情的余地', self.engine.prompt(self.payload)['messages'][1]['content'])

    def test_future_or_unperformed_encounter_is_rejected(self):
        self.payload['context']['encounters'] = [{'chapter': 'west', 'actor': 'zhao', 'approach': 'private'}]
        with self.assertRaises(ValueError):
            self.engine.prompt(self.payload)
        self.payload['context'].update(reversal=True, encounters=[{
            'chapter': 'europe', 'actor': 'roman', 'approach': 'public'}])
        with self.assertRaises(ValueError):
            self.engine.prompt(self.payload)

    def test_seven_context_reaches_the_shared_provider_transport(self):
        self.engine.key = 'test-only-not-a-credential'
        response = SimpleNamespace(returncode=0, stdout=json.dumps({
            'choices': [{'message': {'content': json.dumps({'reply': '陛下，臣愿就眼前这本实收簿作答。'})}}],
            'usage': {'total_tokens': 8}, 'id': 'controlled-provider-response'}))
        with patch('dialogue_proxy.subprocess.run', return_value=response) as transport:
            result = self.engine.generate(self.payload, 'controlled-test')
        self.assertEqual(result['source'], 'model')
        self.assertIn('实收簿', result['reply'])
        transport.assert_called_once()
        self.assertIn('POST', transport.call_args.args[0])


if __name__ == '__main__':
    unittest.main()
