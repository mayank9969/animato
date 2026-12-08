// Approximate grouping of forced-aligned English phonemes into the available
// illustrated mouth poses. This is not a full facial rig.
const roundedPhones = new Set(['OW','UW','UH','W','AW','R']);
const openPhones = new Set(['AA','AE','AH','AO','AY','EH','ER','EY','IH','IY','OY',
  'F','V','TH','DH','S','Z','SH','ZH','CH','JH','L','Y']);
export function poseForPhone(phone) {
  if (roundedPhones.has(phone)) return 'rounded';
  if (openPhones.has(phone)) return 'open';
  return 'closed';
}
export function poseAtTime(phones, seconds) {
  const phone=phones?.find(p=>seconds+1/60>=p.start && seconds+1/60<p.end)?.phone;
  return poseForPhone(phone);
}
