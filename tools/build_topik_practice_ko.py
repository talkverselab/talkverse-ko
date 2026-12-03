#!/usr/bin/env python3
"""TOPIK 말하기 실전연습 원고 → assets/data/topik/practice_ko.json (베트남어앱 OPI 실전연습을 옮김, 사용자 결정 12-03).

한 주제 = 시험관 질문(ko·en) + 칸(slot)마다 보기 2~4개 + 기본/업그레이드 답안 틀. 학습자가 보기를 고르면 답안이 만들어지고, 그 답안을 외운다.
내용은 직접 쓴 것(공식 기출·교재 문장 아님). 화자 = 한국에 온 외국인 학습자 알렉스/스텔라(한국인이라고 하지 않는다).

틀 문법(lib/features/topik/topik_practice_screen.dart TopikPractice.fill 과 같다):
  {칸}        고른 보기의 ko(영어 틀은 en)
  {칸:꼴}     보기의 f[꼴](영어 틀은 fe[꼴], 없으면 en)
  {칸}[이/가] 뒤 조사를 받침에 맞춰 — "받침 있을 때/없을 때"(이/가 · 을/를 · 은/는 · 이에요/예요 · 으로/로 · 이고/고 · 과/와)
보기의 when = {"다른 칸": "그 칸에서 고른 ko" 또는 [ko, ko, …]} — 그 답(들 중 하나)일 때만 보인다
  (의견 문제에서 고른 쪽에 맞는 이유만, 앞 칸과 어긋나는 조합 막기 — 예: '사이즈가 작아서' 뒤에 '한 사이즈 작은 걸로'는 안 보임).
5단계(자료 설명하기) charts = [{type: bar|line, title, title_en, labels, labels_en, values, unit, unit_en, note, note_en}] — 앱이 직접 그린다.
3단계(그림 보고 이야기하기) images = 네 컷 경로(지금은 빈 목록 → 앱은 info 의 장면 설명 네 줄을 보여 준다. 그림은 나중에 그린다).
쓰는 법: python3 tools/build_topik_practice_ko.py
"""
import json, os, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets/data/topik/practice_ko.json')


def O(ko, en, f=None, fe=None, when=None):
    o = {'ko': ko, 'en': en}
    if f:
        o['f'] = f
    if fe:
        o['fe'] = fe
    if when:
        o['when'] = when
    return o


def S(id, ask, ask_en, options):
    return {'id': id, 'ask': ask, 'ask_en': ask_en, 'options': options}


def L(ko, en):
    return {'ko': ko, 'en': en}


def C(type, title, title_en, labels, labels_en, values, unit, unit_en):
    """5단계 자료 그래프 — 앱이 그린다(그림 파일 아님). 숫자는 연습용 가상 자료."""
    assert type in ('bar', 'line') and len(labels) == len(labels_en) == len(values)
    return {'type': type, 'title': title, 'title_en': title_en, 'labels': labels, 'labels_en': labels_en, 'values': values,
            'unit': unit, 'unit_en': unit_en, 'note': '연습용 가상 자료', 'note_en': 'Made-up practice data'}


NAME = S('name', '이름을 골라요', 'Pick your name', [O('알렉스', 'Alex'), O('스텔라', 'Stella')])

TASKS = [
    {'level': 1, 'ko': '질문에 답하기', 'en': 'Answering questions', 'tip': '자기 이야기를 짧고 분명하게 · 해요체', 'tip_en': 'Talk about yourself briefly and clearly · polite -yo style'},
    {'level': 2, 'ko': '상황 역할극', 'en': 'Situation role-play', 'tip': '상대에게 맞는 높임말 · 부탁·제안하기', 'tip_en': 'Polite speech that fits the listener · requests and suggestions'},
    {'level': 3, 'ko': '그림 보고 이야기하기', 'en': 'Telling a story from pictures', 'tip': '그림 순서대로 · 과거형 · 연결하는 말', 'tip_en': 'Follow the picture order · past tense · linking words'},
    {'level': 4, 'ko': '의견 말하기', 'en': 'Giving your opinion', 'tip': '한쪽을 고르고 이유 두 가지', 'tip_en': 'Pick a side and give two reasons'},
    {'level': 5, 'ko': '자료 설명하기', 'en': 'Explaining data', 'tip': '숫자·변화·원인·전망 · 합쇼체', 'tip_en': 'Numbers, change, cause, outlook · formal -mnida style'},
    {'level': 6, 'ko': '사회 문제 토론', 'en': 'Discussing a social issue', 'tip': '장점·문제점·내 의견·해결 방법 · 합쇼체', 'tip_en': 'Pros, problems, your view, solutions · formal -mnida style'},
]

TOPICS = [
    # ── 1. 질문에 답하기 ──
    {
        'id': 'intro', 'level': 1, 'title': '자기소개', 'title_en': 'Introducing yourself',
        'q': L('자기소개를 해 보세요.', 'Please introduce yourself.'),
        'slots': [
            NAME,
            S('country', '어디에서 왔어요?', 'Where are you from?', [O('미국', 'the US'), O('영국', 'the UK'), O('캐나다', 'Canada'), O('호주', 'Australia')]),
            S('purpose', '한국에 왜 왔어요?', 'Why did you come to Korea?', [
                O('한국어를 배우러', 'to learn Korean'), O('여행하러', 'to travel'),
                O('대학교에서 공부하러', 'to study at a university'), O('친구를 만나러', 'to visit a friend')]),
            S('hobby', '취미가 뭐예요?', 'What is your hobby?', [
                O('영화 보기', 'watching movies', {'ing': '영화를 보는'}), O('사진 찍기', 'taking photos', {'ing': '사진을 찍는'}),
                O('요리', 'cooking', {'ing': '요리하는'}), O('등산', 'hiking', {'ing': '등산하는'})]),
            S('stay', '한국에 온 지 얼마나 됐어요?', 'How long have you been in Korea?', [
                O('한 달', 'a month'), O('석 달', 'three months'), O('반년', 'half a year'), O('일 년', 'a year')]),
        ],
        'basic': [
            L('안녕하세요. 저는 {name}[이에요/예요].', "Hello. I'm {name}."),
            L('{country}에서 왔어요.', "I'm from {country}."),
            L('저는 {purpose} 한국에 왔어요.', 'I came to Korea {purpose}.'),
            L('제 취미는 {hobby}[이에요/예요].', 'My hobby is {hobby}.'),
            L('만나서 반가워요.', 'Nice to meet you.'),
        ],
        'upgraded': [
            L('안녕하세요. 제 이름은 {name}[이고/고], {country}에서 왔어요.', "Hello. My name is {name}, and I'm from {country}."),
            L('한국에 온 지 {stay}쯤 됐어요.', "I've been in Korea for about {stay}."),
            L('{purpose} 왔는데, 생각보다 한국 생활이 훨씬 재미있어요.', 'I came {purpose}, and life in Korea is much more fun than I expected.'),
            L('시간이 있을 때는 주로 {hobby:ing} 것을 좋아해요.', 'When I have time, I usually like {hobby}.'),
            L('앞으로 한국어를 더 열심히 공부해서 한국 친구들과 자유롭게 이야기하고 싶어요.', 'I want to study Korean harder so I can talk freely with Korean friends.'),
            L('잘 부탁드려요.', 'I look forward to getting to know you.'),
        ],
    },
    {
        'id': 'weekend', 'level': 1, 'title': '주말 보내기', 'title_en': 'Your weekend',
        'q': L('주말에 보통 뭐 해요?', 'What do you usually do on weekends?'),
        'slots': [
            S('wake', '몇 시쯤 일어나요?', 'What time do you get up?', [O('아홉 시', '9 a.m.'), O('열 시', '10 a.m.'), O('열한 시', '11 a.m.')]),
            S('act', '오전에는 뭐 해요?', 'What do you do in the morning?', [
                O('공원 산책', 'take a walk in the park', {'yo': '공원에서 산책해요', 'go': '공원에서 산책하고'}),
                O('카페에서 공부', 'study Korean at a café', {'yo': '카페에서 한국어 공부를 해요', 'go': '카페에서 한국어 공부를 하고'}),
                O('친구 만나기', 'meet a friend for a chat', {'yo': '친구를 만나서 이야기를 해요', 'go': '친구를 만나서 이야기를 하고'}),
                O('집에서 쉬기', 'relax at home watching dramas', {'yo': '집에서 드라마를 보면서 쉬어요', 'go': '집에서 드라마를 보면서 쉬고'})]),
            S('act2', '오후에는 뭐 해요?', 'What do you do in the afternoon?', [
                O('운동', 'work out at the gym', {'yo': '헬스장에서 운동해요'}),
                O('시장 구경', 'go look around a market', {'yo': '시장에 가서 구경해요'}),
                O('청소와 빨래', 'clean and do the laundry', {'yo': '청소하고 빨래를 해요'}),
                O('자전거 타기', 'ride a bike along the river', {'yo': '강가에서 자전거를 타요'})]),
            S('feel', '그렇게 보내면 어때요?', 'How does that make you feel?', [
                O('스트레스가 풀려서', 'my stress goes away'), O('기분이 상쾌해져서', 'I feel refreshed'), O('힘이 다시 생겨서', 'I get my energy back')]),
        ],
        'basic': [
            L('저는 주말에 보통 {wake}쯤 일어나요.', 'On weekends I usually get up around {wake}.'),
            L('오전에는 {act:yo}.', 'In the morning I {act}.'),
            L('오후에는 {act2:yo}.', 'In the afternoon I {act2}.'),
            L('그래서 주말이 정말 좋아요.', 'So I really like weekends.'),
        ],
        'upgraded': [
            L('평일에는 바빠서 주말에는 조금 늦게 {wake}쯤 일어나요.', "I'm busy on weekdays, so on weekends I get up a little late, around {wake}."),
            L('오전에는 보통 {act:go} 점심을 먹어요.', 'In the morning I usually {act}, and then have lunch.'),
            L('오후에는 {act2:yo}.', 'In the afternoon I {act2}.'),
            L('저녁에는 다음 주 계획을 세우면서 일찍 쉬는 편이에요.', 'In the evening I tend to rest early while planning the next week.'),
            L('이렇게 보내면 {feel} 다음 주를 힘차게 시작할 수 있어요.', 'When I spend it this way, {feel}, so I can start the next week full of energy.'),
        ],
    },
    {
        'id': 'food', 'level': 1, 'title': '좋아하는 한국 음식', 'title_en': 'Your favorite Korean food',
        'q': L('좋아하는 한국 음식이 뭐예요? 왜 좋아해요?', "What's your favorite Korean food, and why?"),
        'slots': [
            S('food', '어떤 음식을 좋아해요?', 'Which food do you like?', [
                O('비빔밥', 'bibimbap'), O('김치찌개', 'kimchi stew'), O('떡볶이', 'tteokbokki'), O('삼계탕', 'ginseng chicken soup')]),
            # 음식에 맞는 이유만(삼계탕은 맵지 않고, 떡볶이는 채소 음식이 아니다)
            S('reason', '왜 좋아해요?', 'Why do you like it?', [
                O('매콤해서', "it's nicely spicy", {'reason': '매콤하기'}, when={'food': ['비빔밥', '김치찌개', '떡볶이']}),
                O('건강에 좋아서', "it's healthy", {'reason': '건강에 좋기'}, when={'food': ['비빔밥', '김치찌개', '삼계탕']}),
                O('채소가 많이 들어가서', 'it has lots of vegetables', {'reason': '채소가 많이 들어가기'}, when={'food': '비빔밥'}),
                O('값이 싸고 배가 불러서', "it's cheap and filling", {'reason': '값이 싸고 배가 부르기'}, when={'food': ['비빔밥', '김치찌개', '떡볶이']}),
                O('먹으면 몸이 따뜻해져서', 'it warms me up', {'reason': '먹으면 몸이 따뜻해지기'}, when={'food': ['김치찌개', '삼계탕']})]),
            S('first', '어디에서 처음 먹어 봤어요?', 'Where did you first try it?', [
                O('친구 집에서', "at a friend's home"), O('학교 식당에서', 'at the school cafeteria'), O('시장에서', 'at a market')]),
        ],
        'basic': [
            L('제가 제일 좋아하는 한국 음식은 {food}[이에요/예요].', 'My favorite Korean food is {food}.'),
            L('{reason} 좋아해요.', 'I like it because {reason}.'),
            L('{first} 처음 먹어 봤어요.', 'I first tried it {first}.'),
            L('일주일에 한 번쯤 먹어요.', 'I eat it about once a week.'),
        ],
        'upgraded': [
            L('한국 음식은 다 좋아하지만, 그중에서도 {food}[을/를] 제일 좋아해요.', 'I like all Korean food, but I like {food} the most.'),
            L('왜냐하면 {reason:reason} 때문이에요.', "That's because {reason}."),
            L('{first} 처음 먹어 봤는데, 그 맛을 잊을 수가 없었어요.', "I first tried it {first}, and I couldn't forget the taste."),
            L('요즘은 집에서 직접 만들어 보기도 해요.', 'These days I sometimes try making it myself at home.'),
            L('고향 친구들이 한국에 오면 꼭 같이 먹으러 가고 싶어요.', 'When my friends from home visit Korea, I really want to take them to eat it.'),
        ],
    },
    # ── 2. 상황 역할극 ──
    {
        'id': 'change_plan', 'level': 2, 'title': '약속 바꾸기', 'title_en': 'Changing plans with a friend',
        'q': L('친구에게 전화해서 약속을 바꾸세요.', 'Call your friend and change your plans.'),
        'info': [L('상황: 토요일에 친구 민수 씨와 영화를 보기로 했어요. 그런데 그날 갈 수 없게 됐어요.',
                   "Situation: You planned to see a movie with your friend Minsu on Saturday, but now you can't go that day.")],
        'slots': [
            NAME,
            S('reason', '왜 못 가요?', "Why can't you go?", [
                O('갑자기 일이 생겨서', 'something suddenly came up'), O('감기에 걸려서', 'I caught a cold'),
                O('가족이 한국에 와서', 'my family is visiting Korea'), O('시험 공부를 해야 해서', 'I have to study for an exam')]),
            S('newday', '언제 만날까요?', 'When shall we meet instead?', [O('일요일', 'on Sunday'), O('다음 주 금요일', 'next Friday'), O('다음 주 토요일', 'next Saturday')]),
            S('time', '몇 시가 좋아요?', 'What time?', [O('오후 두 시', '2 p.m.'), O('저녁 여섯 시', '6 p.m.'), O('저녁 일곱 시 반', '7:30 p.m.')]),
        ],
        'basic': [
            L('여보세요, 민수 씨? 저 {name}[이에요/예요].', "Hello, Minsu? It's {name}."),
            L('미안해요. {reason} 토요일에 영화를 못 볼 것 같아요.', "I'm sorry. I don't think I can see the movie on Saturday because {reason}."),
            L('대신 {newday}에 만날 수 있어요?', 'Can we meet {newday} instead?'),
            L('{time}[은/는] 어때요?', 'How about {time}?'),
            L('정말 미안해요. 그날 팝콘은 제가 살게요.', "I'm really sorry. I'll buy the popcorn that day."),
        ],
        'upgraded': [
            L('여보세요, 민수 씨? 저 {name}[이에요/예요]. 지금 통화 괜찮아요?', "Hello, Minsu? It's {name}. Is now a good time to talk?"),
            L('다름이 아니라 토요일 영화 약속 때문에 전화했어요.', "I'm calling about our movie plan on Saturday."),
            L('정말 미안한데, {reason} 그날은 못 갈 것 같아요.', "I'm really sorry, but I don't think I can go that day because {reason}."),
            L('혹시 {newday}에는 시간 괜찮아요?', 'Are you free {newday}, by any chance?'),
            L('괜찮으면 {time}에 영화관 앞에서 만나요.', "If that works, let's meet in front of the cinema at {time}."),
            L('갑자기 바꿔서 미안해요. 대신 영화 보고 나서 제가 맛있는 거 살게요.', "Sorry for the sudden change. To make up for it, I'll treat you to something nice after the movie."),
        ],
    },
    {
        'id': 'exchange', 'level': 2, 'title': '옷 가게에서 교환하기', 'title_en': 'Exchanging an item at a store',
        'q': L('가게 직원에게 산 물건을 바꿔 달라고 하세요.', 'Ask the store clerk to exchange something you bought.'),
        'info': [L('상황: 어제 이 가게에서 물건을 샀는데 집에 와서 보니 문제가 있어요.', 'Situation: You bought something at this store yesterday, but at home you found a problem.')],
        'slots': [
            S('item', '무엇을 샀어요?', 'What did you buy?', [O('티셔츠', 't-shirt'), O('원피스', 'dress'), O('재킷', 'jacket'), O('운동화', 'pair of sneakers')]),
            S('problem', '무슨 문제가 있어요?', "What's the problem?", [
                O('사이즈가 좀 작아서', "it's a little too small"), O('사이즈가 좀 커서', "it's a little too big"),
                O('여기에 얼룩이 있어서', "there's a stain here"), O('색깔이 사진하고 달라서', 'the color is different from the photo')]),
            # 문제에 맞는 것만(작은데 '한 사이즈 작은 걸로' 같은 조합은 안 보임)
            S('want', '무엇으로 바꾸고 싶어요?', 'What would you like instead?', [
                O('한 사이즈 큰 걸로', 'one a size bigger', when={'problem': '사이즈가 좀 작아서'}),
                O('한 사이즈 작은 걸로', 'one a size smaller', when={'problem': '사이즈가 좀 커서'}),
                O('같은 사이즈 새 걸로', 'a new one in the same size', when={'problem': '여기에 얼룩이 있어서'}),
                O('사진과 같은 색깔로', 'one in the color shown in the photo', when={'problem': '색깔이 사진하고 달라서'}),
                O('다른 디자인으로', 'one in a different style')]),
        ],
        'basic': [
            L('저기요, 어제 여기서 이 {item}[을/를] 샀어요.', 'Excuse me, I bought this {item} here yesterday.'),
            L('그런데 {problem} 바꾸고 싶어요.', "But {problem}, so I'd like to exchange it."),
            L('{want} 바꿔 주세요.', 'Could I get {want} instead?'),
            L('영수증 여기 있어요.', "Here's the receipt."),
        ],
        'upgraded': [
            L('안녕하세요. 어제 여기서 이 {item}[을/를] 샀는데요.', 'Hello. I bought this {item} here yesterday.'),
            L('집에 가서 확인해 보니까 {problem} 교환하러 왔어요.', 'When I checked it at home, {problem}, so I came to exchange it.'),
            L('혹시 {want} 바꿀 수 있을까요?', 'Would it be possible to get {want} instead?'),
            L('가격표도 그대로 있고, 영수증도 가지고 왔어요.', "The price tag is still on, and I've brought the receipt too."),
            L('만약 교환이 어려우면 환불도 괜찮아요.', "If an exchange is difficult, a refund is fine too."),
            L('바쁘신데 도와주셔서 감사합니다.', 'Thank you for helping me when you are busy.'),
        ],
    },
    {
        'id': 'clinic', 'level': 2, 'title': '병원에서 증상 말하기', 'title_en': 'Describing symptoms at a clinic',
        'q': L('의사에게 어디가 아픈지 말하세요.', 'Tell the doctor what is wrong.'),
        'info': [L('상황: 여행 중에 몸이 안 좋아서 동네 병원에 왔어요.', "Situation: You got sick while traveling and came to a local clinic.")],
        'slots': [
            S('symptom', '어디가 아파요?', 'What are your symptoms?', [
                O('두통·열', "I've had a headache and a fever", {'yo': '머리가 아프고 열이 나요', 'so': '머리가 아프고 열이 나서'}),
                O('기침·목', "I've had a cough and a sore throat", {'yo': '기침이 나고 목이 아파요', 'so': '기침이 나고 목이 아파서'}),
                O('배탈', "I've had a stomachache and indigestion", {'yo': '배가 아프고 소화가 안 돼요', 'so': '배가 아프고 소화가 안 돼서'}),
                O('콧물·재채기', "I've had a runny nose and been sneezing a lot", {'yo': '콧물이 나고 재채기를 많이 해요', 'so': '콧물이 나고 재채기를 많이 해서'})]),
            S('since', '언제부터 아팠어요?', 'Since when?', [O('어제부터', 'since yesterday'), O('이틀 전부터', 'for two days'), O('오늘 아침부터', 'since this morning')]),
            # 증상에 맞는 원인만(배탈에 '비를 맞아서'는 안 보임)
            S('cause', '왜 그런 것 같아요?', 'What do you think caused it?', [
                O('요즘 잠을 잘 못 자서', "I haven't been sleeping well lately", when={'symptom': '두통·열'}),
                O('비를 맞아서', 'I got caught in the rain', when={'symptom': ['두통·열', '기침·목', '콧물·재채기']}),
                O('에어컨을 세게 틀고 자서', 'I slept with the air conditioner on high', when={'symptom': ['두통·열', '기침·목', '콧물·재채기']}),
                O('길거리 음식을 많이 먹어서', 'I ate a lot of street food', when={'symptom': '배탈'}),
                O('찬 음료를 너무 많이 마셔서', 'I drank too many cold drinks', when={'symptom': '배탈'})]),
        ],
        'basic': [
            L('안녕하세요, 선생님.', 'Hello, doctor.'),
            L('{since} {symptom:yo}.', '{symptom} {since}.'),
            L('아마 {cause} 그런 것 같아요.', "I think it's because {cause}."),
            L('약을 먹어야 해요?', 'Do I need to take medicine?'),
        ],
        'upgraded': [
            L('안녕하세요, 선생님. 저는 한국에 여행하러 온 외국인이에요.', "Hello, doctor. I'm a foreigner visiting Korea."),
            L('{since} {symptom:so} 너무 힘들어요.', "{symptom} {since}, and it's really hard."),
            L('아마 {cause} 그런 것 같아요.', "I think it's probably because {cause}."),
            L('약을 먹으면 금방 나을까요?', 'Will I get better soon if I take medicine?'),
            L('그리고 다음 주에 비행기를 타야 하는데 괜찮을까요?', 'Also, I have to take a flight next week. Will that be okay?'),
            L('조심해야 할 음식이 있으면 알려 주세요.', 'Please let me know if there are any foods I should avoid.'),
        ],
    },
    # ── 3. 그림 보고 이야기하기 ──
    {
        'id': 'lost_phone', 'level': 3, 'title': '휴대폰을 잃어버린 날', 'title_en': 'The day the phone went missing',
        'q': L('그림을 보고 이야기를 해 보세요.', 'Look at the pictures and tell the story.'),
        'info': [
            L('그림 1: 버스·지하철·택시를 타고 휴대폰으로 음악을 들어요.', 'Picture 1: Riding along, listening to music on the phone.'),
            L('그림 2: 급하게 내려요. 휴대폰은 자리에 그대로 있어요.', 'Picture 2: Getting off in a hurry. The phone is left on the seat.'),
            L('그림 3: 집에서 가방을 열어 보고 깜짝 놀라요.', 'Picture 3: At home, opening the bag in shock.'),
            L('그림 4: 휴대폰을 다시 찾고 웃어요.', 'Picture 4: Getting the phone back and smiling.'),
        ],
        'images': [],  # 네 컷 그림(나중에 그림 — 그때까지 위 장면 설명 네 줄을 보여 준다)
        'slots': [
            NAME,
            S('veh', '무엇을 탔어요?', 'What did they ride?', [O('버스', 'bus'), O('지하철', 'subway'), O('택시', 'taxi')]),
            S('place', '어디에 가고 있었어요?', 'Where were they going?', [O('도서관에', 'to the library'), O('친구 집에', "to a friend's place"), O('시내에', 'downtown')]),
            S('found', '어떻게 찾았어요?', 'How did they get it back?', [
                O('분실물 센터에 전화해서', 'called the lost-and-found center', when={'veh': ['버스', '지하철']}),
                O('택시 회사에 전화해서', 'called the taxi company', when={'veh': '택시'}),
                O('친구 휴대폰으로 전화를 걸어서', "called the phone from a friend's phone"),
                O('경찰서에 가서', 'went to the police station')]),
            S('feel', '기분이 어땠어요?', 'How did they feel?', [O('정말 기뻤어요', 'was really happy'), O('마음이 놓였어요', 'felt so relieved'), O('눈물이 날 뻔했어요', 'almost cried')]),
        ],
        'basic': [
            L('{name} 씨는 {veh}[을/를] 타고 {place} 갔어요.', '{name} took the {veh} {place}.'),
            L('그런데 내릴 때 휴대폰을 자리에 두고 내렸어요.', 'But when getting off, {name} left the phone on the seat.'),
            L('집에 와서 휴대폰이 없는 것을 알고 깜짝 놀랐어요.', 'Back home, {name} noticed the phone was gone and was shocked.'),
            L('그래서 {found} 휴대폰을 찾았어요.', 'So {name} {found} and got it back.'),
            L('휴대폰을 찾아서 {name} 씨는 {feel}.', 'Having found the phone, {name} {feel}.'),
        ],
        'upgraded': [
            L('어느 날 {name} 씨는 {veh}[을/를] 타고 {place} 가고 있었어요.', 'One day, {name} was taking the {veh} {place}.'),
            L('가는 동안 휴대폰으로 음악을 듣다가 잠깐 잠이 들었어요.', 'On the way, {name} was listening to music on the phone and dozed off.'),
            L('잠에서 깨 보니 벌써 내릴 곳이었어요. 너무 급하게 내리는 바람에 휴대폰을 자리에 두고 내리고 말았어요.', 'Waking up, {name} saw it was already the stop. Getting off in such a hurry, {name} ended up leaving the phone on the seat.'),
            L('집에 도착해서 가방을 열어 보니 휴대폰이 없었어요.', 'Arriving home and opening the bag, {name} found the phone was gone.'),
            L('다행히 {found} 휴대폰을 다시 찾을 수 있었어요.', 'Luckily, {name} {found} and was able to get the phone back.'),
            L('휴대폰을 받았을 때 {name} 씨는 {feel}. 그 뒤로는 내리기 전에 꼭 자리를 확인해요.', 'When getting the phone back, {name} {feel}. Since then, {name} always checks the seat before getting off.'),
        ],
    },
    {
        'id': 'rain_picnic', 'level': 3, 'title': '소풍날 내린 비', 'title_en': 'Rain on picnic day',
        'q': L('그림을 보고 이야기를 해 보세요.', 'Look at the pictures and tell the story.'),
        'info': [
            L('그림 1: 맑은 날, 친구들과 공원에 돗자리를 펴요.', 'Picture 1: A sunny day. Spreading a mat in the park with friends.'),
            L('그림 2: 하늘이 어두워지고 비가 쏟아져요.', 'Picture 2: The sky turns dark and rain pours down.'),
            L('그림 3: 다 같이 뛰어서 비를 피해요.', 'Picture 3: Everyone runs to get out of the rain.'),
            L('그림 4: 젖은 옷을 입고 다 같이 웃어요.', 'Picture 4: In wet clothes, everyone is laughing together.'),
        ],
        'images': [],  # 네 컷 그림(나중에 그림)
        'slots': [
            NAME,
            S('friend', '누구하고 갔어요?', 'Who did they go with?', [O('반 친구들과', 'with classmates'), O('룸메이트와', 'with a roommate'), O('회사 동료들과', 'with coworkers')]),
            S('place', '어디로 갔어요?', 'Where did they go?', [O('한강 공원', 'the riverside park'), O('서울숲', 'Seoul Forest'), O('동네 공원', 'the neighborhood park')]),
            S('shelter', '어디로 비를 피했어요?', 'Where did they shelter?', [
                O('근처 편의점으로', 'into a nearby convenience store'), O('작은 카페로', 'into a small café'), O('지하철역 안으로', 'into the subway station')]),
            # 피한 곳에 맞는 것만(카페에서 라면은 안 보임). 마지막 보기 = 그림 4(젖은 옷으로 같이 웃기)
            S('after', '거기에서 뭘 했어요?', 'What did they do there?', [
                O('라면을 먹으면서 이야기했어요', 'ate ramyeon and chatted', when={'shelter': '근처 편의점으로'}),
                O('따뜻한 음료를 마시면서 몸을 녹였어요', 'warmed up with hot drinks', when={'shelter': ['근처 편의점으로', '작은 카페로']}),
                O('비가 그칠 때까지 기다렸어요', 'waited until the rain stopped', when={'shelter': '지하철역 안으로'}),
                O('서로 젖은 모습을 보고 한참 웃었어요', "looked at how soaked everyone was and laughed for a long time")]),
        ],
        'basic': [
            L('주말에 {name} 씨는 {friend} {place}[으로/로] 소풍을 갔어요.', 'On the weekend, {name} went on a picnic to {place} {friend}.'),
            L('그런데 갑자기 하늘이 어두워지고 비가 왔어요.', 'But suddenly the sky got dark and it started to rain.'),
            L('우산이 없어서 {shelter} 뛰어 들어갔어요.', 'Nobody had an umbrella, so they ran {shelter}.'),
            L('거기에서 {after}.', 'There they {after}.'),
            L('소풍은 제대로 못 했지만 즐거운 하루였어요.', "The picnic didn't really happen, but it was a fun day."),
        ],
        'upgraded': [
            L('날씨가 좋은 주말, {name} 씨는 {friend} {place}[으로/로] 소풍을 갔어요.', 'On a sunny weekend, {name} went on a picnic to {place} {friend}.'),
            L('돗자리를 펴고 도시락을 꺼내려고 할 때 갑자기 하늘이 어두워졌어요.', 'Just as they spread a mat and were about to take out their lunch, the sky suddenly turned dark.'),
            L('곧 비가 쏟아지기 시작했고, 우산을 가져온 사람은 아무도 없었어요.', 'Soon the rain began pouring down, and nobody had brought an umbrella.'),
            L('그래서 모두 짐을 챙겨서 {shelter} 뛰어 들어갔어요.', 'So everyone grabbed their things and ran {shelter}.'),
            L('옷은 다 젖었지만 거기에서 {after}.', 'Their clothes were soaked, but there they {after}.'),
            L('계획대로 되지는 않았지만 오히려 더 기억에 남는 하루가 됐어요.', "It didn't go as planned, but it turned out to be an even more memorable day."),
        ],
    },
    # ── 4. 의견 말하기 ──
    {
        'id': 'online_class', 'level': 4, 'title': '온라인 수업과 교실 수업', 'title_en': 'Online vs classroom classes',
        'q': L('온라인 수업과 교실 수업 중에서 어느 쪽이 더 좋다고 생각해요? 이유를 말해 보세요.',
               'Which do you think is better, online classes or classroom classes? Give your reasons.'),
        'slots': [
            S('side', '어느 쪽이 더 좋아요?', 'Which do you prefer?', [O('온라인 수업', 'online classes'), O('교실 수업', 'classroom classes')]),
            S('r1', '첫 번째 이유는요?', 'Your first reason?', [
                O('시간과 장소를 자유롭게 정할 수 있어서', 'I can choose the time and place freely', {'reason': '시간과 장소를 자유롭게 정할 수 있기'}, when={'side': '온라인 수업'}),
                O('모르는 부분을 다시 볼 수 있어서', "I can replay the parts I don't understand", {'reason': '모르는 부분을 다시 볼 수 있기'}, when={'side': '온라인 수업'}),
                O('오가는 시간이 줄어서', 'it saves travel time', {'reason': '오가는 시간이 줄기'}, when={'side': '온라인 수업'}),
                O('선생님께 바로 질문할 수 있어서', 'I can ask the teacher questions right away', {'reason': '선생님께 바로 질문할 수 있기'}, when={'side': '교실 수업'}),
                O('친구들과 같이 연습할 수 있어서', 'I can practice with classmates', {'reason': '친구들과 같이 연습할 수 있기'}, when={'side': '교실 수업'}),
                O('집중이 더 잘 돼서', 'I can concentrate better', {'reason': '집중이 더 잘 되기'}, when={'side': '교실 수업'})]),
            S('r2', '두 번째 이유는요?', 'Your second reason?', [
                O('비용이 적게 들어서', 'it costs less', {'reason': '비용이 적게 들기'}, when={'side': '온라인 수업'}),
                O('제 속도에 맞춰 공부할 수 있어서', 'I can study at my own pace', {'reason': '제 속도에 맞춰 공부할 수 있기'}, when={'side': '온라인 수업'}),
                O('말하기 연습을 많이 할 수 있어서', 'I get more speaking practice', {'reason': '말하기 연습을 많이 할 수 있기'}, when={'side': '교실 수업'}),
                O('규칙적으로 생활할 수 있어서', 'I can keep a regular daily routine', {'reason': '규칙적으로 생활할 수 있기'}, when={'side': '교실 수업'})]),
        ],
        'basic': [
            L('저는 {side}[이/가] 더 좋다고 생각해요.', 'I think {side} are better.'),
            L('{r1} 좋아요.', 'They are good because {r1}.'),
            L('그리고 {r2} 좋아요.', 'Also, they are good because {r2}.'),
            L('그래서 저는 {side}[을/를] 더 좋아해요.', 'So I prefer {side}.'),
        ],
        'upgraded': [
            L('사람마다 생각이 다르겠지만, 저는 {side}[이/가] 더 낫다고 생각해요.', 'Opinions may differ, but I think {side} are better.'),
            L('첫째, {r1:reason} 때문이에요.', 'First, because {r1}.'),
            L('둘째, {r2:reason} 때문이에요.', 'Second, because {r2}.'),
            L('물론 단점도 있지만 저한테는 장점이 더 크다고 생각해요.', 'Of course there are downsides, but for me the advantages are bigger.'),
            L('특히 저처럼 한국어를 배우는 외국인 학생에게는 {side}[이/가] 더 도움이 될 거예요.', 'Especially for foreign students learning Korean like me, {side} will be more helpful.'),
        ],
    },
    {
        'id': 'city_country', 'level': 4, 'title': '도시와 시골', 'title_en': 'City or countryside',
        'q': L('도시와 시골 중에서 어디에서 살고 싶어요? 이유를 말해 보세요.', 'Would you rather live in the city or the countryside? Give your reasons.'),
        'slots': [
            S('side', '어디에서 살고 싶어요?', 'Where would you like to live?', [
                O('도시', 'the city', {'plan': '지금처럼 도시에서 계속 살고 싶어요'}, {'plan': "I'd like to keep living in the city as I do now"}),
                O('시골', 'the countryside', {'plan': '시골에서 한번 살아 보고 싶어요'}, {'plan': "I'd like to try living in the countryside"})]),
            S('r1', '첫 번째 이유는요?', 'Your first reason?', [
                O('교통이 편리해서', 'transportation is convenient', {'reason': '교통이 편리하기'}, when={'side': '도시'}),
                O('일자리가 많아서', 'there are more jobs', {'reason': '일자리가 많기'}, when={'side': '도시'}),
                O('공연이나 전시를 보기 쉬워서', "it's easy to see shows and exhibitions", {'reason': '공연이나 전시를 보기 쉽기'}, when={'side': '도시'}),
                O('공기가 맑아서', 'the air is clean', {'reason': '공기가 맑기'}, when={'side': '시골'}),
                O('조용하고 여유로워서', "it's quiet and relaxed", {'reason': '조용하고 여유롭기'}, when={'side': '시골'}),
                O('자연을 가까이에서 느낄 수 있어서', 'you can enjoy nature up close', {'reason': '자연을 가까이에서 느낄 수 있기'}, when={'side': '시골'})]),
            S('r2', '두 번째 이유는요?', 'Your second reason?', [
                O('병원이나 가게가 가까워서', 'hospitals and shops are close by', {'reason': '병원이나 가게가 가깝기'}, when={'side': '도시'}),
                O('다양한 사람을 만날 수 있어서', 'you can meet all kinds of people', {'reason': '다양한 사람을 만날 수 있기'}, when={'side': '도시'}),
                O('생활비가 덜 들어서', 'living costs are lower', {'reason': '생활비가 덜 들기'}, when={'side': '시골'}),
                O('이웃과 가깝게 지낼 수 있어서', 'you can be close with your neighbors', {'reason': '이웃과 가깝게 지낼 수 있기'}, when={'side': '시골'})]),
        ],
        'basic': [
            L('저는 {side}에서 살고 싶어요.', 'I want to live in {side}.'),
            L('{r1} 좋아요.', "It's good because {r1}."),
            L('또 {r2} 좋아요.', "Also, it's good because {r2}."),
            L('그래서 저한테는 {side}[이/가] 더 잘 맞아요.', 'So {side} suits me better.'),
        ],
        'upgraded': [
            L('도시와 시골은 각각 장점이 있지만, 저는 {side}에서 사는 것이 더 좋다고 생각해요.', 'The city and the countryside each have their merits, but I think living in {side} is better.'),
            L('가장 큰 이유는 {r1:reason} 때문이에요.', 'The biggest reason is that {r1}.'),
            L('그리고 {r2:reason} 때문에 생활이 더 만족스러울 것 같아요.', 'Also, because {r2}, I think life would be more satisfying.'),
            L('한국에서 더 오래 지내게 된다면 {side:plan}.', 'If I end up staying in Korea longer, {side:plan}.'),
        ],
    },
    # ── 5. 자료 설명하기 ──
    {
        'id': 'free_time_survey', 'level': 5, 'title': '대학생 여가 활동 조사', 'title_en': "Survey: students' free time",
        'q': L('다음 자료를 보고 설명하십시오. 그리고 변화의 이유와 앞으로의 모습을 이야기하십시오.',
               'Explain the data below. Then talk about the reason for the change and what may happen next.'),
        'charts': [
            C('bar', '대학생 여가 활동 (500명)', "Students' free-time activities (500 people)",
              ['동영상 보기', '운동', '친구 만나기', '게임', '기타'], ['Watching videos', 'Exercise', 'Meeting friends', 'Games', 'Other'],
              [38, 22, 20, 12, 8], '%', '%'),
            C('bar', '운동하는 대학생 비율', 'Students who exercise', ['10년 전', '올해'], ['10 years ago', 'This year'], [12, 22], '%', '%'),
        ],
        'slots': [
            S('cause', '운동이 왜 늘었을까요?', 'Why did exercise go up?', [
                O('건강에 대한 관심이 높아졌기', 'interest in health has grown'),
                O('집 근처에 운동 시설이 많아졌기', 'there are more fitness facilities near home'),
                O('운동 영상을 보고 따라 하는 사람이 늘었기', 'more people follow along with workout videos')]),
            S('predict', '앞으로 어떻게 될까요?', 'What will happen next?', [
                O('운동하는 학생이 계속 늘어날', 'the number of students who exercise will keep rising'),
                O('영상을 보면서 운동하는 사람이 더 많아질', 'more people will exercise while watching videos')]),
            S('mine', '나는 어때요?', 'What about you?', [
                O('저도 요즘 운동을 자주 하는 편입니다', 'I also tend to exercise often these days'),
                O('저는 아직 동영상을 보는 시간이 더 많습니다', 'I still spend more time watching videos')]),
        ],
        'basic': [
            L('대학생 500명에게 여가 시간에 무엇을 하는지 물어보았습니다.', '500 university students were asked what they do in their free time.'),
            L('동영상 보기가 38%로 가장 많았고, 운동이 22%로 그 뒤를 이었습니다.', 'Watching videos was the most common at 38%, followed by exercise at 22%.'),
            L('운동은 10년 전 12%에서 22%로 늘었습니다.', 'Exercise rose from 12% ten years ago to 22%.'),
            L('이것은 {cause} 때문입니다.', 'This is because {cause}.'),
        ],
        'upgraded': [
            L('이 자료는 대학생 500명을 대상으로 여가 활동을 조사한 결과입니다.', 'This data shows the results of a survey on the free-time activities of 500 university students.'),
            L('조사 결과 동영상 보기가 38%로 가장 높게 나타났고, 그다음은 운동 22%, 친구 만나기 20% 순이었습니다.', 'Watching videos came out highest at 38%, followed by exercise at 22% and meeting friends at 20%.'),
            L('특히 운동은 10년 전 12%에서 22%로 크게 증가했습니다.', 'In particular, exercise rose sharply from 12% ten years ago to 22%.'),
            L('이러한 변화는 {cause} 때문인 것으로 보입니다.', 'This change seems to be because {cause}.'),
            L('앞으로도 {predict} 것으로 예상됩니다.', 'It is expected that {predict}.'),
            L('개인적으로 {mine}.', 'Personally, {mine}.'),
        ],
    },
    {
        'id': 'tourists', 'level': 5, 'title': '외국인 관광객 변화', 'title_en': 'Change in foreign visitors',
        'q': L('다음 자료를 보고 관광객의 변화와 원인, 앞으로 필요한 일을 설명하십시오.',
               'Explain the change in visitors, its cause, and what needs to be done next.'),
        'charts': [
            C('line', '한국을 찾은 외국인 관광객 수', 'Foreign visitors to Korea', ['4년 전', '3년 전', '2년 전', '작년', '올해'],
              ['4 yrs ago', '3 yrs ago', '2 yrs ago', 'Last year', 'This year'], [300, 420, 580, 750, 900], '만 명', '×10,000 people'),
            C('bar', '방문 목적', 'Purpose of visit', ['쇼핑', '음식', '드라마·공연 장소', '자연'], ['Shopping', 'Food', 'Drama & concert spots', 'Nature'],
              [35, 30, 20, 15], '%', '%'),
        ],
        'slots': [
            S('cause', '왜 늘었을까요?', 'Why did the number grow?', [
                O('한국 드라마와 노래가 세계적으로 인기를 얻었기', 'Korean dramas and songs became popular worldwide'),
                O('항공편이 늘고 입국 절차가 쉬워졌기', 'there are more flights and entry procedures got easier'),
                O('한국 음식을 소개하는 영상이 많아졌기', 'more videos introduce Korean food')]),
            S('need', '앞으로 무엇이 필요할까요?', 'What is needed next?', [
                O('외국어 안내를 늘려야', 'we should add more foreign-language signs and guides'),
                O('지방 관광지도 더 알려야', 'we should promote places outside the big cities more'),
                O('외국인도 교통 카드를 쉽게 쓸 수 있게 해야', 'we should make it easy for foreigners to use transit cards too')]),
        ],
        'basic': [
            L('한국을 찾는 외국인 관광객이 크게 늘었습니다.', 'The number of foreign visitors to Korea has risen sharply.'),
            L('4년 전에는 300만 명이었지만 올해는 900만 명이 되었습니다.', 'It was 3 million four years ago, but it reached 9 million this year.'),
            L('방문 목적은 쇼핑이 35%로 가장 많았습니다.', 'Shopping was the top purpose at 35%.'),
            L('관광객이 늘어난 것은 {cause} 때문입니다.', 'Visitors increased because {cause}.'),
        ],
        'upgraded': [
            L('이 자료는 한국을 찾은 외국인 관광객 수와 방문 목적을 보여 줍니다.', 'This data shows the number of foreign visitors to Korea and their purposes.'),
            L('관광객 수는 4년 전 300만 명에서 올해 900만 명으로 세 배가 되었습니다.', 'The number of visitors tripled, from 3 million four years ago to 9 million this year.'),
            L('방문 목적을 보면 쇼핑이 35%로 가장 높았고, 음식이 30%, 드라마·공연 장소가 20%로 뒤를 이었습니다.', 'Looking at the purposes, shopping was highest at 35%, followed by food at 30% and drama and concert spots at 20%.'),
            L('이렇게 관광객이 증가한 것은 {cause} 때문이라고 할 수 있습니다.', 'This increase can be explained by the fact that {cause}.'),
            L('앞으로 더 많은 관광객이 한국을 즐길 수 있도록 {need} 할 것입니다.', 'So that more visitors can enjoy Korea, {need}.'),
        ],
    },
    # ── 6. 사회 문제 토론 ──
    {
        'id': 'remote_work', 'level': 6, 'title': '재택근무', 'title_en': 'Working from home',
        'q': L('재택근무가 늘어나고 있습니다. 재택근무의 장점과 문제점을 말하고 자신의 의견을 이야기하십시오.',
               'Working from home is increasing. Talk about its advantages and problems, and give your opinion.'),
        'slots': [
            S('pro', '장점은요?', 'An advantage?', [
                O('출퇴근 시간이 줄어든다는', 'commuting time is reduced'), O('일과 생활의 균형을 맞추기 쉽다는', "it's easier to balance work and life"),
                O('사무실 비용을 줄일 수 있다는', 'office costs can be cut')]),
            S('con', '문제점은요?', 'A problem?', [
                O('동료와 소통하기 어렵다는', "it's hard to communicate with coworkers"), O('일과 휴식의 경계가 흐려진다는', 'the line between work and rest gets blurry'),
                O('혼자 일해서 외로움을 느낄 수 있다는', 'people may feel lonely working alone')]),
            S('stance', '내 의견은요?', 'Your opinion?', [
                O('재택근무를 더 늘려야', 'working from home should be expanded'),
                O('사무실 근무와 재택근무를 함께 해야', 'office work and working from home should be combined'),
                O('재택근무를 필요할 때만 해야', 'working from home should be used only when needed')]),
            # 고른 문제점에 맞는 해결책만
            S('solution', '문제를 줄이려면요?', 'How can we reduce the problems?', [
                O('정기적으로 화상 회의를 하는', 'hold regular video meetings', when={'con': ['동료와 소통하기 어렵다는', '혼자 일해서 외로움을 느낄 수 있다는']}),
                O('근무 시간을 분명하게 정하는', 'set clear working hours', when={'con': '일과 휴식의 경계가 흐려진다는'}),
                O('집 안에 일하는 공간을 따로 만드는', 'set aside a separate workspace at home', when={'con': '일과 휴식의 경계가 흐려진다는'}),
                O('일주일에 한두 번은 사무실에서 만나는', 'meet at the office once or twice a week', when={'con': ['동료와 소통하기 어렵다는', '혼자 일해서 외로움을 느낄 수 있다는']})]),
        ],
        'basic': [
            L('요즘 집에서 일하는 사람이 많아졌습니다.', 'These days more people work from home.'),
            L('재택근무의 좋은 점은 {pro} 것입니다.', 'The good point of working from home is that {pro}.'),
            L('하지만 {con} 문제도 있습니다.', 'But there is also the problem that {con}.'),
            L('저는 {stance} 한다고 생각합니다.', 'I think {stance}.'),
        ],
        'upgraded': [
            L('최근 기술이 발달하면서 재택근무를 하는 회사가 점점 늘어나고 있습니다.', 'With recent advances in technology, more and more companies are letting people work from home.'),
            L('재택근무의 가장 큰 장점은 {pro} 점입니다.', 'The biggest advantage of working from home is that {pro}.'),
            L('반면에 {con} 단점도 있습니다.', 'On the other hand, there is the drawback that {con}.'),
            L('이러한 점을 생각해 볼 때 저는 {stance} 한다고 생각합니다.', 'Considering these points, I think {stance}.'),
            L('그리고 이런 문제를 줄이려면 {solution} 것이 좋겠습니다.', 'And to reduce this problem, it would be good to {solution}.'),
            L('이렇게 하면 회사와 직원 모두에게 도움이 될 것입니다.', 'This way, it will benefit both companies and employees.'),
        ],
    },
    {
        'id': 'disposables', 'level': 6, 'title': '일회용품 줄이기', 'title_en': 'Cutting down on disposables',
        'q': L('일회용품 사용이 늘고 있습니다. 문제점과 해결 방법에 대해 자신의 의견을 이야기하십시오.',
               'The use of disposable products is growing. Give your opinion on the problems and how to solve them.'),
        'slots': [
            S('problem', '어떤 문제가 생겨요?', 'What problem does it cause?', [
                O('바다와 땅이 오염된다는', 'the sea and land get polluted'), O('쓰레기 처리 비용이 늘어난다는', 'waste disposal costs rise'),
                O('동물들이 피해를 입는다는', 'animals are harmed')]),
            S('personal', '개인은 무엇을 해야 해요?', 'What should individuals do?', [
                O('텀블러를 가지고 다니는', 'carrying a reusable cup'), O('장바구니를 사용하는', 'using a reusable shopping bag'),
                O('배달 음식을 시킬 때 일회용 수저를 받지 않는', 'refusing disposable cutlery with delivery food')]),
            S('gov', '정부와 기업은요?', 'And the government and companies?', [
                O('일회용 컵 보증금 제도를 넓혀야', 'the cup deposit system should be expanded'),
                O('재활용하기 쉬운 포장재를 써야', 'packaging that is easy to recycle should be used'),
                O('친환경 제품을 파는 가게를 지원해야', 'stores selling eco-friendly products should be supported')]),
        ],
        'basic': [
            L('요즘 일회용품을 너무 많이 사용하고 있습니다.', 'These days we use far too many disposable products.'),
            L('일회용품을 많이 쓰면 {problem} 문제가 생깁니다.', 'Using many disposables causes the problem that {problem}.'),
            L('그래서 개인은 {personal} 습관을 가져야 합니다.', 'So individuals should make a habit of {personal}.'),
            L('그리고 사회적으로는 {gov} 합니다.', 'Also, as a society, {gov}.'),
        ],
        'upgraded': [
            L('편리하다는 이유로 일회용 컵과 비닐봉지를 쓰는 사람이 많습니다.', 'Many people use disposable cups and plastic bags because they are convenient.'),
            L('그러나 일회용품 사용이 계속 늘어나면 {problem} 심각한 문제가 생깁니다.', 'However, if their use keeps growing, it causes the serious problem that {problem}.'),
            L('이 문제를 해결하려면 먼저 개인이 {personal} 습관을 가져야 합니다.', 'To solve this, individuals should first make a habit of {personal}.'),
            L('작은 습관이라도 많은 사람이 함께하면 큰 변화를 만들 수 있습니다.', 'Even a small habit can make a big difference when many people do it together.'),
            L('또한 정부와 기업 차원에서 {gov} 합니다.', 'In addition, at the level of government and business, {gov}.'),
            L('개인과 사회가 함께 노력한다면 깨끗한 환경을 지킬 수 있을 것입니다.', 'If individuals and society work together, we will be able to protect a clean environment.'),
        ],
    },
]

REF = re.compile(r'\{(\w+)(?::(\w+))?\}(?:\[([^\]]+)\])?')
JOSA = {'이/가', '을/를', '은/는', '이에요/예요', '으로/로', '이고/고', '과/와'}


def opts(slot, ans):
    """이 답(ans)에서 보이는 보기 — 앱 TopikPractice.options 와 같다."""
    def ok(v, got):
        return got in v if isinstance(v, list) else got == v
    return [o for o in slot['options'] if all(ok(v, ans.get(k)) for k, v in (o.get('when') or {}).items())]


def combos(t):
    """고를 수 있는 모든 조합(칸 차례대로)."""
    out = [{}]
    for s in t['slots']:
        nxt = []
        for a in out:
            os_ = opts(s, a)
            assert os_, (t['id'], s['id'], a)  # 어떤 앞 답에서도 보기가 하나는 남는다
            nxt += [{**a, s['id']: o['ko']} for o in os_]
        out = nxt
    return out


def check():
    ids = set()
    for t in TOPICS:
        assert t['id'] not in ids, t['id']
        ids.add(t['id'])
        assert 1 <= t['level'] <= 6
        slots = {s['id']: s for s in t['slots']}
        for s in t['slots']:
            assert 2 <= len(s['options']) <= 6, (t['id'], s['id'])
            for o in s['options']:
                for k, v in (o.get('when') or {}).items():
                    assert list(slots).index(k) < list(slots).index(s['id']), (t['id'], s['id'], k)  # 앞 칸만
                    for one in (v if isinstance(v, list) else [v]):
                        assert one in [x['ko'] for x in slots[k]['options']], (t['id'], s['id'], k, one)
        assert combos(t)
        if t['level'] == 3:
            assert isinstance(t.get('images'), list) and len(t['images']) in (0, 4), t['id']
        if t['level'] == 5:
            assert t.get('charts'), t['id']
        for lv in ('basic', 'upgraded'):
            for line in t[lv]:
                for side in ('ko', 'en'):
                    for m in REF.finditer(line[side]):
                        sid, form, josa = m.groups()
                        assert sid in slots, (t['id'], line[side])
                        if side == 'ko' and form:
                            assert all(form in (o.get('f') or {}) for o in slots[sid]['options']), (t['id'], sid, form)
                        assert josa is None or josa in JOSA, (t['id'], josa)


def main():
    check()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w', encoding='utf-8') as f:
        json.dump({'tasks': TASKS, 'topics': TOPICS}, f, ensure_ascii=False, separators=(',', ':'))
        f.write('\n')
    print(OUT, len(TOPICS), 'topics', os.path.getsize(OUT), 'bytes')


if __name__ == '__main__':
    main()
