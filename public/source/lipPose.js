import patches from './lip-patches.json';
import phones from './english-phones.json';
import durations from './audio-durations.json';
import {poseAtTime} from './visemes';

// Shared by the preview and manual browser export.
export function lipPose(image, frame, lang, cues) {
  const t=frame/30;
  const selected=cues[lang];
  const index=selected.findIndex((cue,i)=>t>=cue.start && t<(lang==='en'&&i<durations.length?cue.start+durations[i]:cue.end));
  const patch=patches[image];
  if(!patch) return null;
  let pose='closed';
  if(index>=0 && patch.speaker===selected[index].speaker) {
    const local=t-selected[index].start;
    pose=lang==='en' ? poseAtTime(phones[index],local) : (Math.floor(local*5)%2===0?'open':'closed');
  }
  if(pose==='rounded' && !patch.rounded) pose='open';
  if((patch.shape==='closed' && pose==='open') || (patch.shape==='open' && pose==='closed')) return null;
  return {patch, path:`/lips/patches/${pose==='rounded'?`${image}-round`:image}.png?v=3`};
}
