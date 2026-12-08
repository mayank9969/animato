import positions from './lip-patches.json';
// Framing follows the shot, never the start/end of a dialogue cue.
// This prevents a false 'cut' when a subtitle or spoken line starts/stops.
const speakers=['Gary','Leo','Gary','Leo','Gary','Leo','Gary','Leo','Gary','Leo','Gary','Leo'];
export function framing(image, shot) {
  if (image==='insert02') return null; // Already a close-up.
  const pos=positions[image];
  if (!pos || pos.speaker!==speakers[shot]) return null;
  const x=pos.left+pos.width/2, y=pos.top+pos.height/2-6;
  const scale=1.45;
  const clamp=v=>Math.min(0,Math.max(100*(1-scale),v));
  return {transform:`translate(${clamp(50-scale*x)}%, ${clamp(38-scale*y)}%) scale(${scale})`,transformOrigin:'0 0'};
}
