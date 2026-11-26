/// The week-1 mic spike tests (docs/SPIKE-week1-mic.md).
enum MicTest {
  gainNormal(
    'Gain A: normal volume',
    'Read the sentence at your NORMAL interview volume, then tap Done.',
    gainSentence,
  ),
  gainQuiet(
    'Gain B: quieter',
    'Read the SAME sentence clearly QUIETER (same distance from the phone), then tap Done.',
    gainSentence,
  ),
  noise(
    'Noise: 1-min answer, fan on',
    'Turn a fan on. Answer "Tell me about a project you are proud of" for about 1 minute, '
        'with 2-3 thinking pauses. Let the app end the turn by itself (don\'t tap Done).',
    null,
  ),
  pitch(
    'Pitch + transcript passage',
    'Read the passage naturally: questions rising, statements falling. Then tap Done.',
    pitchPassage,
  ),
  echoTail(
    'Echo tail after TTS',
    'Stay SILENT. The interviewer speaks, then the mic records 3 s. '
        'Any speech detected = the TTS tail leaked into the mic.',
    null,
  ),
  free('Free take', 'Say anything. Ends by silence rule or Done.', null),
  session(
    'Session: mic always open',
    'A mini interview. The phone asks a question; answer when the mic pulses '
        '(short answers are fine). The mic stays open the whole session and is '
        'ignored while the phone speaks. Keep the screen on. Tap "End session" to stop early.',
    null,
  );

  const MicTest(this.label, this.instructions, this.referenceText);
  final String label;
  final String instructions;
  final String? referenceText;
}

const gainSentence =
    'I improved the API response time by adding an index to the orders table.';

const pitchPassage =
    'Did you finish the report? Yes, I finished it this morning. '
    'Was it difficult? Not really, but the last section took longer than I expected. '
    'Can you send it today? Of course, I will send it before lunch.';

const echoTailTtsText = 'Tell me about a project you are proud of.';

/// Questions the session test cycles through.
const sessionQuestions = [
  'Tell me about yourself.',
  'Describe a project you are proud of.',
  'What is a REST API, in simple words?',
  'Tell me about a time you fixed a bug under pressure.',
  'How do you handle disagreement in a team?',
  'Why do you want this job?',
];
