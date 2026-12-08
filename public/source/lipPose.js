import patches from './lip-patches.json';
import phones from './english-phones.json';
import durations from './audio-durations.json';
import hiDurations from './hi-audio-durations.json';
import hiEnvelopes from './hi-envelopes.json';
import {poseAtTime} from './visemes';

// Shared by the preview and manual browser export.
export function lipPose(image, frame, lang, cues) {
  const t=frame/30;
  const selected=cues[lang];
  const lengths=lang==='hi'?hiDurations:durations;
  const index=selected.findIndex((cue,i)=>t>=cue.start && t<cue.start+(lengths[i]||0));
  const patch=patches[image];
  if(!patch) return null;
  let pose='closed';
  if(index>=0 && patch.speaker===selected[index].speaker) {
    const local=t-selected[index].start;
    pose=lang==='en' ? poseAtTime(phones[index],local) : ((hiEnvelopes[index]?.[Math.max(0,Math.floor(local*30))]||0)>.2?'open':'closed');
  }
  if(pose==='rounded' && !patch.rounded) pose='open';
  if((patch.shape==='closed' && pose==='open') || (patch.shape==='open' && pose==='closed')) return null;
  return {patch, path:`/lips/patches/${pose==='rounded'?`${image}-round`:image}.png?v=3`};
}
