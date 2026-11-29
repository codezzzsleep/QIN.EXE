#!/usr/bin/env python3
"""Seven-chapter reply/speech service. Actor/fact authority stays in server data."""
import argparse
import json
import os
import pathlib

import dialogue_proxy
import speech_service

ROOT = pathlib.Path(__file__).resolve().parents[2]
PUBLIC_MOTIVES = {
    'zhao': '想抢在会盟前立功，并保住皇帝对自己的信任。',
    'steppe': '希望保住部众与家属，试探秦军是否值得信任。',
    'merchant': '希望保住商利与商队安全，在契约上争取有利条件。',
    'roman': '维护使团体面与城邦利益，不愿在谈判中被轻视。',
    'navigator': '希望真实的船和人都有抵达与返程的机会。',
    'yan': '在意自己呈报地方情况的考绩，不愿失去皇帝的信任。',
}
APPROACH_MEMORIES = {
    'public': '皇帝曾把已查明的凭据摆在众人面前，请你当堂作答。',
    'private': '皇帝曾让你近前，留出亲口交代实情的余地。',
    'firm': '皇帝曾止住空泛保证，要你对亲历与签名逐项负责。',
}


class SevenEngine(dialogue_proxy.Engine):
    def prompt(self, payload):
        if not isinstance(payload, dict):
            raise ValueError('invalid request')
        text, context = payload.get('text'), payload.get('context')
        if not isinstance(text, str) or not 1 <= len(text) <= 400 or not isinstance(context, dict):
            raise ValueError('invalid context')
        if context.get('campaign') != 'seven':
            raise ValueError('invalid campaign')
        chapter = next((item for item in self.data['chapters'] if item['id'] == context.get('chapter')), None)
        if not chapter:
            raise ValueError('invalid chapter')
        actor_id = context.get('actor')
        companion = context.get('companion', '')
        if companion and companion not in self.data['advisers']:
            raise ValueError('invalid companion')
        if actor_id not in chapter['actors'] and (not companion or actor_id != companion):
            raise ValueError('invalid speaker')
        if actor_id not in self.data['characters']:
            raise ValueError('unknown speaker')
        ids = context.get('evidence', [])
        if not isinstance(ids, list) or len(ids) > 8 or any(not isinstance(key, str) or key not in chapter['evidence'] for key in ids):
            raise ValueError('invalid evidence')
        actor = self.data['characters'][actor_id]
        motive = PUBLIC_MOTIVES.get(actor_id, actor['motive'])
        facts = [{key: value for key, value in chapter['evidence'][proof].items() if key != 'anomaly'} for proof in ids]
        asked = context.get('asked', [])
        question_ids = {q['id'] for q in chapter['questions']}
        if not isinstance(asked, list) or len(asked) > len(question_ids) or any(not isinstance(q, str) or q not in question_ids for q in asked):
            raise ValueError('invalid heard questions')
        authored = [chapter['opening']]
        authored += [{'actor': q['actor'], 'text': q['text']} for q in chapter['questions']
                     if q['id'] in asked and (not q.get('after_reversal') or context.get('reversal') is True)]
        if context.get('reversal') is True:
            authored.append(chapter['reversal'])
        lines = [line['text'] for line in authored if line['actor'] == actor_id]
        encounters = context.get('encounters', [])
        if not isinstance(encounters, list) or len(encounters) > 7:
            raise ValueError('invalid encounter memory')
        memories = []
        current_index = self.data['chapters'].index(chapter)
        for encounter in encounters:
            if not isinstance(encounter, dict) or set(encounter) != {'chapter', 'actor', 'approach'}:
                raise ValueError('invalid encounter memory')
            prior = next((c for c in self.data['chapters'] if c['id'] == encounter['chapter']), None)
            if not prior or self.data['chapters'].index(prior) > current_index:
                raise ValueError('unreached encounter')
            if prior is chapter and context.get('reversal') is not True:
                raise ValueError('unreached confrontation')
            if encounter['actor'] != prior['reversal']['actor'] or encounter['approach'] not in APPROACH_MEMORIES:
                raise ValueError('invalid encounter identity')
            if encounter['actor'] == actor_id:
                memories.append(APPROACH_MEMORIES[encounter['approach']])
        system = (
            '你在架空秦朝七关互动短剧中扮演' + actor['name'] + '，身份：' + actor['office'] + '。'
            '动机：' + motive + '。玩家是秦始皇。只返回JSON对象{"reply":"..."}，以人物口吻用40到160字中文回应。'
            '只依据眼前的已知凭据、既有台词和立场，不知道就承认未核实。不得创造证据、招募、疆域、粮数或已执行军令；'
            '未提供的后续台词与案卷不得猜测或提前揭露。可以表达害怕、犹疑和立场，不能以自白代替尚未发生的举证反转。'
            '不得替皇帝选择诏令，正式执行仍须本人检视和盖玺。不得透露隐藏民心、结局条件或未查明事实。'
            '这是历史科幻架空，不冒充真实史实。回应有人的情绪与立场，避免报告式分析或接口术语。'
        )
        user = {'战区': chapter['region'], '时间': chapter['time'], '既有台词': lines,
                '已经实际查明的凭据': facts, '你实际经历的问话方式': memories, '皇帝的质询': text}
        return {'model': self.model, 'messages': [{'role': 'system', 'content': system},
                                                {'role': 'user', 'content': json.dumps(user, ensure_ascii=False)}],
                'max_tokens': 1800, 'reasoning_effort': 'low', 'temperature': 0.55}


class Handler(dialogue_proxy.Handler):
    def do_POST(self):
        if self.path not in ('/api/seven-dialogue', '/api/seven-speech'):
            return self.respond(404, {})
        self.path = '/api/dialogue' if self.path.endswith('dialogue') else '/api/speech'
        return super().do_POST()

    def do_GET(self):
        self.path = '/api/health' if self.path == '/api/seven-health' else self.path
        return super().do_GET()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--port', type=int, default=8069)
    args = parser.parse_args()
    definition = json.loads((ROOT / 'data/seven_campaign.json').read_text(encoding='utf-8'))
    # Same established voice profiles as fixed clips, no client credentials.
    profiles = json.loads((ROOT / 'data/seven_voices.json').read_text(encoding='utf-8'))
    speech_service.VOICES.update(profiles)
    Handler.engine = SevenEngine(definition, os.getenv('MINIMAX_API_KEY', ''), os.getenv('QIN_DIALOGUE_MODEL', 'MiniMax-M3.1-Flash'))
    Handler.speech = speech_service.SpeechService(os.getenv('MINIMAX_API_KEY', ''))
    dialogue_proxy.http.server.ThreadingHTTPServer(('127.0.0.1', args.port), Handler).serve_forever()
