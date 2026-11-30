/// Learn tab content (owner design 2026-11-27): step-by-step TRACKS of 5 levels. Each
/// level is a different kind of exercise (read a sentence → read a paragraph → listen and
/// repeat → short Q&A → interview question…), unlocked by passing the one before. Every
/// track also has a randomizer: a random question from the interview topic banks, judged
/// on that track's skill. Lessons and tips have variants, so the explanation changes.
library;

import 'dart:math';

/// What is judged.
enum PracticeKind {
  /// How you spoke (pace, pauses, fillers…): /v1/practice/speech, no AI judge.
  speech,

  /// What you said and its structure: /v1/answers/evaluate.
  answer,
}

/// What you do in a level.
enum ExerciseFormat {
  /// Text shown on screen; read it aloud (reading accuracy is checked too).
  read,

  /// The interviewer says a sentence; you repeat it (text hidden until afterwards).
  repeat,

  /// A question; answer in your own words.
  answer,
}

class Lesson {
  const Lesson({required this.title, required this.points, this.example});
  final String title;
  final List<String> points;
  final String? example;
}

class Level {
  const Level(this.n, this.title, this.goal, this.format, this.prompts,
      {this.kind, this.seconds, this.passScore});
  final int n;
  final String title, goal;
  final ExerciseFormat format;
  final List<String> prompts;
  final PracticeKind? kind; // null = the track's kind
  final int? seconds; // rough target length shown to the user
  final int? passScore; // answer levels: answer score needed to pass
}

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.kind,
    required this.lessons,
    required this.tips,
    required this.levels,
    this.focus = const [],
    this.questionType = 'technical',
    this.reflection = 'What did you change the second time, and what will you keep doing?',
  });
  final String id, title, subtitle, questionType, reflection;
  final PracticeKind kind;
  final List<String> focus; // speech_feedback keys this track trains
  final List<Lesson> lessons; // variants: a different one each time
  final List<String> tips; // variants
  final List<Level> levels; // exactly 5
}

/// One round on screen: a level, or the randomizer (level 0).
class Practice {
  Practice({
    required this.track,
    required this.level,
    required this.format,
    required this.kind,
    required this.prompts,
    this.seconds,
    this.passScore,
    this.title,
    this.fromBank = false,
  });
  final Track track;
  final int level; // 1-5, or 0 = random question
  final ExerciseFormat format;
  final PracticeKind kind;
  final List<String> prompts;
  final int? seconds, passScore;
  final String? title;

  /// Random question from the topic banks: "New question" fetches another one.
  final bool fromBank;

  static final _rng = Random();
  late final Lesson lesson = track.lessons[_rng.nextInt(track.lessons.length)];
  late final String tip = track.tips[_rng.nextInt(track.tips.length)];

  factory Practice.level(Track t, Level l) => Practice(
        track: t, level: l.n, format: l.format, kind: l.kind ?? t.kind, prompts: l.prompts,
        seconds: l.seconds, passScore: l.passScore, title: 'Level ${l.n} · ${l.title}');

  /// Randomizer: one question fetched from the topic banks; same skill is judged.
  factory Practice.random(Track t, String question, {bool fromBank = true}) => Practice(
        track: t, level: 0, format: ExerciseFormat.answer, kind: t.kind, prompts: [question],
        seconds: 45, title: fromBank ? 'Random question' : 'Your question', fromBank: fromBank);
}

const reflectionGeneral =
    "Think about it: what would a strong candidate have said that you didn't? Try adding it next time.";

// ------------------------------------------------------------------ shared reading texts
const _shortReads = [
  'Good communication is a skill you can practise every day.',
  'I enjoy solving problems and explaining my thinking clearly.',
  'A clear answer starts with the main point and then gives one example.',
  'Every project teaches you something, even the ones that fail.',
];
const _paragraphs = [
  'Last year I built a small web app for my university society. It started as a simple sign-up '
      'form, but soon we needed payments, reminders and a dashboard. I learned to plan before I '
      'code, to test with real users early, and to keep each feature small. The app now handles '
      'more than five hundred members.',
  'A database index works like the index at the back of a book. Instead of reading every page, '
      'you look up the word and jump straight to the right place. Indexes make reads much faster, '
      'but they take space and slow down writes, so we add them only where queries need them.',
  'Good teams talk early and often. When something is unclear, they ask. When something goes '
      'wrong, they fix it first and look for blame never. And when something goes well, they '
      'share the credit. That is the kind of team I want to work in.',
];
const _repeatLines = [
  'I would start by understanding the problem, then choose the simplest solution that works.',
  'In my last project, I reduced the page load time by half by caching the results.',
  'My main strength is that I learn quickly and I am not afraid to ask questions.',
  'The key trade-off here is speed versus consistency, and it depends on the use case.',
];
const _shortQs = [
  'What did you do last weekend?',
  'What is your favourite subject, and why?',
  'Describe the place where you study or work.',
  'What is a skill you are learning right now?',
];
const _interviewQs = [
  'Tell me about yourself.',
  'Why should we hire you?',
  'Tell me about a project you are proud of.',
  'What is your biggest strength, with an example?',
];

// ------------------------------------------------------------------ 1. Voice training
const voiceTracks = [
  Track(
    id: 'pace', title: 'Pace', subtitle: 'Speak at 130–160 words a minute',
    kind: PracticeKind.speech, focus: ['pace', 'speaking_speed', 'speed_up'],
    lessons: [
      Lesson(title: 'Find a steady pace', points: [
        'Interviewers follow you best at about 130–160 words a minute.',
        'Too fast sounds nervous; too slow, or long gaps, sounds unsure.',
        'Finish each sentence, then breathe at the full stop.',
      ]),
      Lesson(title: 'Speed is about breathing', points: [
        'Rushing usually means you are not breathing between sentences.',
        'One idea per sentence keeps your pace natural.',
        'If you notice you are speeding up, slow down on the next sentence, not mid-word.',
      ]),
      Lesson(title: 'Talk like you explain to a friend', points: [
        'Imagine the listener is taking notes: give them time.',
        'Short sentences help you stay steady.',
        'Your words can be quick; the pauses between sentences set the pace.',
      ]),
    ],
    tips: [
      'Say one idea per sentence and breathe at every full stop.',
      'Slow down on the first sentence; the rest will follow.',
      'Imagine the listener writing down what you say.',
    ],
    levels: [
      Level(1, 'Read a sentence', 'Read it at a calm, steady pace', ExerciseFormat.read, _shortReads),
      Level(2, 'Read a paragraph', 'Keep the same pace from start to end', ExerciseFormat.read, _paragraphs),
      Level(3, 'Listen and repeat', 'Repeat the line at the interviewer\'s pace', ExerciseFormat.repeat, _repeatLines),
      Level(4, 'Quick answer', 'Answer in about 30 seconds at a steady pace', ExerciseFormat.answer, _shortQs, seconds: 30),
      Level(5, 'Interview question', 'Stay steady even while you think', ExerciseFormat.answer, _interviewQs, seconds: 60),
    ],
  ),
  Track(
    id: 'pauses', title: 'Pauses', subtitle: 'Pause between sentences, not inside them',
    kind: PracticeKind.speech, focus: ['pauses'],
    lessons: [
      Lesson(title: 'Use pauses on purpose', points: [
        'A pause at a full stop sounds confident and gives the listener time.',
        'A pause in the middle of a sentence sounds like you lost the thread.',
        'Plan the whole sentence before you start it.',
      ]),
      Lesson(title: 'Silence is your friend', points: [
        'One or two seconds of silence between ideas feels natural to listeners.',
        'Stopping mid-sentence to search for a word is what to avoid.',
        'If you need to think, finish the sentence first, then pause.',
      ]),
    ],
    tips: [
      'Think first, then say the whole sentence in one go.',
      'Pause only where a comma or full stop would be.',
      'If you lose a word, finish the sentence simply instead of stopping.',
    ],
    levels: [
      Level(1, 'Read with pause marks', 'Pause briefly at every  /  and nowhere else', ExerciseFormat.read, [
        'I studied computer science / and I love building things. / My last project / was a chat app for my class.',
        'First, / I understand the problem. / Then, / I pick the simplest solution. / Finally, / I test it.',
      ]),
      Level(2, 'Read a paragraph', 'Pause at full stops only', ExerciseFormat.read, _paragraphs),
      Level(3, 'Three steps', 'Say "First… Then… Finally…" with a pause between steps', ExerciseFormat.answer, [
        'Explain how you make a cup of tea in three steps.',
        'Explain how you prepare for an exam in three steps.',
        'Explain how you would fix a bug in three steps.',
      ], seconds: 30),
      Level(4, 'Explain a topic', 'No pauses in the middle of sentences', ExerciseFormat.answer, _shortQs, seconds: 45),
      Level(5, 'Think, then speak', 'Take a silent moment to think, then answer smoothly', ExerciseFormat.answer, _interviewQs, seconds: 60),
    ],
  ),
  Track(
    id: 'fillers', title: 'Fillers', subtitle: 'Replace um, uh and like with silence',
    kind: PracticeKind.speech, focus: ['fillers', 'hedges'],
    lessons: [
      Lesson(title: 'Silence beats "um"', points: [
        'Aim for one filler a minute or fewer.',
        'When you need time to think, close your mouth and pause silently.',
        'Hedges like "I think maybe" weaken a correct answer. Say it plainly.',
      ]),
      Lesson(title: 'Catch the filler before it comes', points: [
        'Fillers appear when you start talking before you know what to say.',
        'Take a breath before answering; it gives your brain a head start.',
        'Replace "I think maybe" with "I would".',
      ]),
      Lesson(title: 'Fillers are a habit, not a flaw', points: [
        'Everyone uses fillers; interviewers notice when there are many.',
        'Practising short answers without them builds the habit fast.',
        'Slowing down slightly reduces fillers on its own.',
      ]),
    ],
    tips: [
      'When you feel an "um" coming, stop and pause silently instead.',
      'Take one breath before you start answering.',
      'Say "I would…" instead of "I think maybe…".',
    ],
    levels: [
      Level(1, 'Read cleanly', 'Read without adding any um or uh', ExerciseFormat.read, _shortReads),
      Level(2, 'Repeat cleanly', 'Repeat the line exactly, no fillers', ExerciseFormat.repeat, _repeatLines),
      Level(3, 'Two-sentence intro', 'Introduce yourself in two sentences, no fillers', ExerciseFormat.answer, [
        'Introduce yourself in two sentences.',
        'Describe your favourite project in two sentences.',
      ], seconds: 20),
      Level(4, 'Explain something you know', '45 seconds, aim for zero fillers', ExerciseFormat.answer, _shortQs, seconds: 45),
      Level(5, 'Interview question', 'Pause silently whenever you need time', ExerciseFormat.answer, _interviewQs, seconds: 60),
    ],
  ),
  Track(
    id: 'pitch', title: 'Expressive voice', subtitle: 'Vary your pitch, stress key words',
    kind: PracticeKind.speech, focus: ['pitch'],
    lessons: [
      Lesson(title: "Don't sound flat", points: [
        'A flat voice sounds bored, even when the content is good.',
        'Stress the one key word in each sentence: "the INDEX made it faster".',
        'Aim for 3 semitones or more of pitch variation.',
      ]),
      Lesson(title: 'Let your voice move', points: [
        'Your voice should go up on important words and settle at the end.',
        'Smiling slightly while speaking adds warmth you can hear.',
        'Imagine telling a friend good news.',
      ]),
    ],
    tips: [
      'Pick the key word of each sentence and say it a little higher and stronger.',
      'Smile slightly while you speak.',
      'Tell it like good news to a friend.',
    ],
    levels: [
      Level(1, 'Stress the CAPITAL words', 'Say the capitalised words stronger', ExerciseFormat.read, [
        'The INDEX made the query TEN times faster.',
        'I didn\'t just FIX the bug, I made sure it NEVER came back.',
        'Our team SHIPPED the feature a WEEK early.',
      ]),
      Level(2, 'One line, three ways', 'Read each line with a different feeling', ExerciseFormat.read, [
        'We finished the project. (happy)  We finished the project? (surprised)  We finished the project. (serious)',
        'It works. (relieved)  It works? (unsure)  It works! (excited)',
      ]),
      Level(3, 'Read a story', 'Read it like you are telling it to a friend', ExerciseFormat.read, _paragraphs),
      Level(4, 'Something you love', 'Describe it with energy for 30 seconds', ExerciseFormat.answer, [
        'Describe a hobby you love.',
        'Describe the best day you had this year.',
        'Describe a place you would love to visit.',
      ], seconds: 30),
      Level(5, 'Pitch yourself', 'Sell yourself in 45 seconds', ExerciseFormat.answer, [
        'Why should we hire you?',
        'What makes you a good teammate?',
      ], seconds: 45),
    ],
  ),
  Track(
    id: 'trailing', title: 'Strong endings', subtitle: 'Keep your volume to the last word',
    kind: PracticeKind.speech, focus: ['trailing'],
    lessons: [
      Lesson(title: 'Finish your sentences', points: [
        'Fading out at the end of a sentence sounds unsure.',
        'Keep the same volume until the last word, then stop.',
        'Short, complete sentences make this easier.',
      ]),
      Lesson(title: 'Land the last word', points: [
        'The last word of a sentence is often the most important one.',
        'Breathe before the sentence, not during it, so you have air for the end.',
        'Imagine the last word has to reach the back of the room.',
      ]),
    ],
    tips: [
      'Say the last word of each sentence as clearly as the first.',
      'Take a breath before each sentence so you have air for the end.',
      'Imagine your last word has to reach the back of the room.',
    ],
    levels: [
      Level(1, 'Read short statements', 'Keep the last word strong', ExerciseFormat.read, _shortReads),
      Level(2, 'Read a paragraph', 'Strong endings on every sentence', ExerciseFormat.read, _paragraphs),
      Level(3, 'Listen and repeat', 'Repeat with a clear last word', ExerciseFormat.repeat, _repeatLines),
      Level(4, 'Three reasons', 'Give three reasons, each ending strongly', ExerciseFormat.answer, [
        'Give three reasons to learn programming.',
        'Give three reasons a company should hire you.',
        'Give three reasons to exercise regularly.',
      ], seconds: 30),
      Level(5, 'Interview question', 'Finish every sentence clearly', ExerciseFormat.answer, _interviewQs, seconds: 60),
    ],
  ),
];

// ------------------------------------------------------------------ 2. Answer structure
const structureTracks = [
  Track(
    id: 'star', title: 'STAR stories', subtitle: 'Behavioural answers with a clear result',
    kind: PracticeKind.answer, questionType: 'behavioural',
    reflection: 'Did your story have a clear Result this time? What number or outcome could you add?',
    lessons: [
      Lesson(title: 'The STAR pattern', points: [
        'Situation (20%): where and when, in one or two sentences.',
        'Task (15%): what you had to achieve.',
        'Action (35%): what YOU did, step by step. Say "I", not "we".',
        'Result (30%): what changed: a number, time saved, a user outcome.',
      ], example: 'Our checkout API was timing out at peak (S). I had to fix it before a sale (T). '
          'I profiled the slow query and added an index on order_id (A). Latency dropped from 2 s '
          'to 200 ms and the sale ran without errors (R).'),
      Lesson(title: 'STAR in 60 seconds', points: [
        'Spend about 10 seconds on Situation and Task together.',
        'Spend most of your time on your Actions.',
        'End with a Result you can measure, even roughly.',
      ], example: 'My group project had no plan two weeks before the deadline (S/T). I split the '
          'work into tasks, set daily check-ins and took the hardest part myself (A). We submitted '
          'two days early and got the top grade in the class (R).'),
    ],
    tips: [
      'Spend most of your time on Action, and always end with a concrete Result.',
      'Say "I did", not "we did": the interviewer is hiring you.',
      'Add one number to your Result: time, percentage, people helped.',
    ],
    levels: [
      Level(1, 'Read a model answer', 'Read it aloud and notice the four parts', ExerciseFormat.read, [
        'At my internship, our app crashed every Friday. I was asked to find the cause. I added '
            'logging, found a memory leak in the image loader and fixed it. Crashes dropped to zero '
            'and the team adopted my logging setup.',
        'In a group project, two teammates disagreed about the design. I had to keep us on track. '
            'I set up a short meeting, listed pros and cons of both, and we picked one together. We '
            'finished on time and both felt heard.',
      ], kind: PracticeKind.speech),
      Level(2, 'An everyday story', 'Use all four parts in a simple story', ExerciseFormat.answer, [
        'Tell me about a time you fixed something at home or at university.',
        'Tell me about a time you helped a friend with a problem.',
      ], seconds: 45, passScore: 50),
      Level(3, 'Teamwork', 'Make your own actions clear', ExerciseFormat.answer, [
        'Tell me about a time you disagreed with a teammate.',
        'Tell me about a time you worked in a team that was struggling.',
      ], seconds: 60, passScore: 55),
      Level(4, 'A failure', 'End with what you learned and a number', ExerciseFormat.answer, [
        'Tell me about a time you missed a deadline.',
        'Tell me about a mistake you made and what you learned.',
      ], seconds: 60, passScore: 60),
      Level(5, 'Pressure and leadership', 'A complete STAR answer under pressure', ExerciseFormat.answer, [
        'Tell me about a time you had to lead without being the leader.',
        'Tell me about the hardest problem you have solved.',
      ], seconds: 90, passScore: 65),
    ],
  ),
  Track(
    id: 'answer_first', title: 'Answer first', subtitle: 'Technical answers that get to the point',
    kind: PracticeKind.answer,
    reflection: 'Was your first sentence a direct answer? What example worked best?',
    lessons: [
      Lesson(title: 'Answer, why, example', points: [
        'Start with a one-sentence direct answer.',
        'Then explain why, or how it works.',
        'Finish with a short real example.',
      ], example: "A process has its own memory; threads share their process's memory (answer). "
          'That makes threads cheaper but they need locks for shared data (why). For example, a '
          'web server uses threads to handle many requests at once (example).'),
      Lesson(title: 'Lead with the headline', points: [
        'Interviewers decide in the first few seconds whether you know it.',
        'Say the answer before the background, never the other way round.',
        'One concrete example beats three abstract ones.',
      ], example: 'Caching stores results so we don\'t recompute them (answer). It cuts latency and '
          'load on the database (why). For example, we cached product pages for five minutes and '
          'response time dropped by 80% (example).'),
    ],
    tips: [
      'Say the answer in your very first sentence, then why, then one example.',
      'Start with "In short, …" to force yourself to answer first.',
      'Pick one real example you know well.',
    ],
    levels: [
      Level(1, 'Read a model answer', 'Read it and notice answer → why → example', ExerciseFormat.read, [
        'An API is a set of rules that lets two programs talk to each other. It hides the details so '
            'each side can change independently. For example, a weather app calls a weather API to '
            'get the forecast.',
        'A database index is a lookup structure that makes reads faster. It works like a book\'s '
            'index, so the database skips scanning every row. For example, an index on email makes '
            'login lookups instant.',
      ], kind: PracticeKind.speech),
      Level(2, 'One-sentence answer', 'Answer in one clear sentence first', ExerciseFormat.answer, [
        'What is an API?',
        'What is a variable?',
        'What is the cloud?',
      ], seconds: 20, passScore: 50),
      Level(3, 'Answer and why', 'Answer, then explain why or how', ExerciseFormat.answer, [
        'Why do we use version control?',
        'What is the difference between authentication and authorisation?',
      ], seconds: 40, passScore: 55),
      Level(4, 'Answer, why, example', 'All three parts', ExerciseFormat.answer, [
        'What is a database index and when would you not use one?',
        'Why would you use a cache, and what can go wrong?',
      ], seconds: 60, passScore: 60),
      Level(5, 'Compare two things', 'A crisp comparison with an example', ExerciseFormat.answer, [
        'What is the difference between a process and a thread?',
        'What is the difference between SQL and NoSQL databases?',
      ], seconds: 60, passScore: 65),
    ],
  ),
];

// ------------------------------------------------------------------ 3. Question practice
const commonTrack = Track(
  id: 'common', title: 'Common questions', subtitle: 'The questions almost every interview has',
  kind: PracticeKind.answer, questionType: 'behavioural',
  lessons: [
    Lesson(title: 'How to handle common questions', points: [
      'Prepare a short version of your story; don\'t memorise it word for word.',
      'Connect every answer to the job you want.',
      'Keep it to about a minute, then stop.',
    ]),
    Lesson(title: 'Be specific', points: [
      'A real example beats a list of adjectives.',
      'Name the project, the tool or the number.',
      'End on something positive that points forward.',
    ]),
  ],
  tips: [
    'Lead with your main point, add one concrete example, then stop.',
    'Connect your answer to the job you are applying for.',
    'Keep it to about a minute.',
  ],
  levels: [
    Level(1, 'Read a strong answer', 'Read a model answer aloud and notice its shape', ExerciseFormat.read, [
      "I'm a final-year computer science student who loves building things people use. Last "
          "semester I built a booking app for our society that now has five hundred users. I'm "
          "looking for a role where I can keep shipping real features and learn from a strong team.",
      "I'm a backend developer with one year of internship experience. I enjoy making slow "
          "systems fast: at my internship I cut an API's response time in half. Next, I want to "
          "work on products at a larger scale.",
    ], kind: PracticeKind.speech),
    Level(2, 'Warm-up', 'Short, friendly answers', ExerciseFormat.answer, [
      'Tell me about yourself.',
      'What do you enjoy doing outside work or study?',
    ], seconds: 45, passScore: 50),
    Level(3, 'Motivation', 'Show why you want this', ExerciseFormat.answer, [
      'Why do you want to work here?',
      'Why did you choose your field?',
    ], seconds: 45, passScore: 55),
    Level(4, 'Strengths and weaknesses', 'Prove it with an example, end on a positive', ExerciseFormat.answer, [
      'What is your greatest strength?',
      'What is your greatest weakness?',
      'Why should we hire you?',
    ], seconds: 60, passScore: 60),
    Level(5, 'Curveballs', 'Stay calm and structured', ExerciseFormat.answer, [
      'Where do you see yourself in five years?',
      'Tell me about a failure and what you learned.',
      'Explain a technical concept to someone non-technical.',
    ], seconds: 60, passScore: 65),
  ],
);

/// "Read your own text" (Voice training): any text you write, judged on pace, pauses,
/// fillers and reading accuracy. No levels.
const readingTrack = Track(
  id: 'reading', title: 'Reading', subtitle: 'Read your own text aloud',
  kind: PracticeKind.speech, focus: ['pace', 'speaking_speed', 'pauses', 'fillers'],
  lessons: [
    Lesson(title: 'Read like you are talking', points: [
      'Read at your talking pace, not faster.',
      'Pause at commas and full stops; nowhere else.',
      'Look one phrase ahead so you never stop mid-sentence.',
    ]),
    Lesson(title: 'Reading out loud is practice for speaking', points: [
      'Your own self-introduction is a great text to practise.',
      'Read it a few times; each time, look at the screen less.',
      'Aim for every word right (85% accuracy or more).',
    ]),
  ],
  tips: [
    'Look one phrase ahead while you read.',
    'Pause at every full stop and take a breath.',
    'Read it once more, a little slower than feels natural.',
  ],
  levels: [],
);

List<Track> get allTracks => [...voiceTracks, ...structureTracks, commonTrack];
