/// Interviewers (owner request 2026-11-27): named people whose traits show in HOW they
/// ask questions (the backend adds the matching personality to the interviewer prompt,
/// app/engine/personas.py) and, with the premium voice on, in how they sound (Google's
/// Indian English Gemini library voices).
class Interviewer {
  const Interviewer(this.id, this.name, this.gender, this.age, this.traits, this.howTheyAsk,
      this.voiceId, {this.recommended = false});
  final String id, name, gender, traits, howTheyAsk, voiceId;
  final int age;
  final bool recommended;
}

const interviewers = [
  Interviewer('ananya', 'Ananya', 'Female', 30, 'Professional yet approachable',
      'Clear, well-scoped questions; a brief "good" when you get it right.', 'en-in-advisor-6',
      recommended: true),
  Interviewer('kavya', 'Kavya', 'Female', 37, 'Warm and encouraging',
      'Real-world situations; gentle next steps when you struggle.', 'en-in-assistant-3'),
  Interviewer('meera', 'Meera', 'Female', 49, 'Objective and direct',
      'No small talk; asks for the exact term, number or step.', 'en-in-advisor-11'),
  Interviewer('rohan', 'Rohan', 'Male', 36, 'Calm and structured',
      'Breaks big topics into step-by-step questions.', 'en-in-advisor-3', recommended: true),
  Interviewer('arjun', 'Arjun', 'Male', 40, 'Curious about your experience',
      '"How did you…" and "What happened when…" questions.', 'en-in-advisor-1'),
  Interviewer('vikram', 'Vikram', 'Male', 45, 'Challenging, senior-style',
      "Probes trade-offs and edge cases; plays devil's advocate.", 'en-in-techagent-11'),
];

Interviewer? interviewerById(String id) {
  for (final i in interviewers) {
    if (i.id == id) return i;
  }
  return null;
}
