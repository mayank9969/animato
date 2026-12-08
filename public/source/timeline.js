import hiBoundaries from './hi-boundaries.json';
export const enBoundaries=[0,5.2,8.6,14.6,19.6,24.2,32.6,39,44,49.4,54.8,57.2,63.5];
export function boundariesFor(lang){return lang==='hi'?hiBoundaries:enBoundaries;}
export function sceneFrame(frame,lang,shot){
  if(lang!=='hi')return frame;
  const t=frame/30,from=hiBoundaries[shot],span=hiBoundaries[shot+1]-from;
  const p=Math.min(1,Math.max(0,(t-from)/span));
  return Math.floor((enBoundaries[shot]+p*(enBoundaries[shot+1]-enBoundaries[shot]))*30);
}
