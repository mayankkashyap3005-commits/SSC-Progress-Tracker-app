import 'dart:math';

final _r = Random();
T pick<T>(List<T> l) => l[_r.nextInt(l.length)];

/// Revision reminders. {n} = number of chapters, {exam} = days to exam.
const revTitles = [
  '🔥 Revision ka waqt, champion!',
  '⏰ Aaj ka revision bula raha hai',
  '🧠 Dimaag ko thoda refresh karo',
  '📚 Padha hua yaad rakhna hai na?',
  '🎯 Selection ki taraf ek kadam',
  '💪 Aaj bhi jeetna hai!',
  '🚀 Chalo shuru karte hain',
  '⚡ 20 minute, bas itna chahiye',
  '🏆 Inspector wali kursi wait kar rahi hai',
  '🌅 Nayi subah, naya revision',
];

const revBodies = [
  '{n} chapter ka revision due hai. Jo aaj dohraoge, wo exam mein yaad aayega.',
  '{n} chapter tumhara intezaar kar rahe hain. Exam mein sirf {exam} din bache hain!',
  'Revision hi asli padhai hai. Aaj {n} chapter nipta do 💯',
  'Bhoolne se pehle dohra lo! {n} chapter, chai ke saath ☕',
  'Topper banne ka formula: padho, dohrao, phir dohrao. Aaj {n} chapter.',
  '{exam} din baad exam hall mein khud ko thank you bologe. Aaj {n} chapter revise karo.',
  'Thoda sa aaj, bahut sara exam ke din. {n} chapter ready hain.',
  'Mehnat khamoshi se karo, result shor machayega. {n} revision baaki.',
  'Phone side mein, notes saamne. {n} chapter, chalo!',
  'Kal wale tum aaj wale tumhe thank you bolenge. {n} chapter revise karo 🙌',
];

const nudgeTitles = [
  '👀 Revision hua kya?',
  '⏳ Abhi bhi time hai!',
  '🙃 Bhool to nahi gaye?',
  '🔔 Ek chhota sa reminder',
  '💡 Bas 15 minute nikaalo',
];

const nudgeBodies = [
  'Ho gaya to app mein ✓ laga do, streak bachi rahegi 🔥',
  'Aaj ka revision abhi baaki hai. Thoda sa kar lo, maza aayega.',
  'Consistency hi talent hai. Ek chapter abhi dohra lo.',
  'Exam {exam} din door hai. Aaj ka kaam aaj!',
  'Chhota step bhi step hai. Ek topic hi sahi 💪',
];

const planTitles = ['✅ Kal ka plan banao', '🌙 Sone se pehle ek kaam', '📝 Kal ko easy banao', '🗓️ Plan = aadhi jeet'];
const planBodies = [
  'Kal ke 3 targets abhi likh lo, subah seedha padhai shuru.',
  '2 minute mein kal ka plan, kal 2 ghante bachenge.',
  'Jo plan karta hai, wahi topper banta hai. Kal ke targets set karo.',
  'Aaj ka hisaab, kal ka plan. Chalo jaldi se!',
];

const congrats = ['🎉 Shabash!', '🔥 Zabardast!', '💪 Ek aur done!', '🏆 Champion!', '⭐ Badhiya!', '🚀 Aage badho!', '✅ Ho gaya!'];

String fill(String s, int n, int exam) => s.replaceAll('{n}', '$n').replaceAll('{exam}', '$exam');
