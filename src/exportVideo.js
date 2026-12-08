import {coverage,imageAt} from './coverage';
import {framing} from './camera';
import {lipPose} from './lipPose';
import patches from './lip-patches.json';
import cues from './timing.json';

const duration=63.5, fps=30, width=720, height=1280;
const boundaries=[0,5.2,8.6,14.6,19.6,24.2,32.6,39,44,49.4,54.8,57.2,duration];
function image(url) { return new Promise((resolve,reject)=>{const i=new Image();i.onload=()=>resolve(i);i.onerror=()=>reject(new Error(`Could not load ${url}`));i.src=url;}); }
function fitCover(ctx,im,w,h){const scale=Math.max(w/im.width,h/im.height),iw=im.width*scale,ih=im.height*scale;ctx.drawImage(im,(w-iw)/2,(h-ih)/2,iw,ih);}
function wrappedLines(ctx,text,max){const lines=[];let line='';for(const word of text.split(/\s+/)){const trial=line?`${line} ${word}`:word;if(ctx.measureText(trial).width>max&&line){lines.push(line);line=word}else line=trial;}if(line)lines.push(line);return lines;}
function drawFrame(ctx,images,frame,lang){
  const t=frame/fps;
  const shot=Math.max(0,boundaries.findIndex((v,i)=>i<12&&t>=v&&t<boundaries[i+1]));
  const scene=imageAt(frame,shot);const key=`/scenes/${scene.image}.png?v=5`;
  const cue=cues[lang].find(c=>t>=c.start&&t<c.end);
  ctx.clearRect(0,0,width,height);ctx.fillStyle='#302a24';ctx.fillRect(0,0,width,height);
  ctx.save();const style=framing(scene.image,shot);
  if(style){const m=style.transform.match(/translate\(([-\d.]+)%, ([-\d.]+)%\) scale\(([-\d.]+)\)/);if(m){ctx.translate(width*Number(m[1])/100,height*Number(m[2])/100);ctx.scale(Number(m[3]),Number(m[3]));}}
  fitCover(ctx,images.get(key),width,height);
  const lip=lipPose(scene.image,frame,lang,cues);
  if(lip){const {patch,path}=lip,im=images.get(path);if(im)ctx.drawImage(im,width*patch.left/100,height*patch.top/100,width*patch.width/100,height*patch.height/100);}
  ctx.restore();
  const shade=ctx.createLinearGradient(0,height*.65,0,height);shade.addColorStop(0,'transparent');shade.addColorStop(1,'rgba(0,0,0,.65)');ctx.fillStyle=shade;ctx.fillRect(0,height*.65,width,height*.35);
  if(cue){ctx.save();ctx.textAlign='center';ctx.textBaseline='middle';ctx.shadowColor='rgba(0,0,0,.9)';ctx.shadowBlur=7;ctx.lineWidth=4;ctx.strokeStyle='#131513';ctx.font='700 30px sans-serif';const lines=wrappedLines(ctx,cue.text,width*.84);const lineHeight=38;const lastY=height*.925;const firstY=lastY-(lines.length-1)*lineHeight;ctx.fillStyle='#f4c58a';ctx.font='700 21px sans-serif';ctx.fillText(cue.speaker.toUpperCase(),width/2,firstY-34);ctx.font='700 30px sans-serif';ctx.fillStyle='#fff9eb';lines.forEach((line,i)=>{ctx.strokeText(line,width/2,firstY+i*lineHeight);ctx.fillText(line,width/2,firstY+i*lineHeight)});ctx.restore();}
  if(shot===11){const items=lang==='en'?['JUST WALK AWAY','TAX HIM $50']:['BAS NIKAL JATA','FINE SAHI THA'];ctx.save();ctx.textAlign='center';ctx.textBaseline='middle';ctx.font='700 29px sans-serif';items.forEach((label,i)=>{const x=width*.09,y=height*(.30+i*.055),w=width*.82,h=53;ctx.fillStyle='rgba(24,38,30,.9)';ctx.fillRect(x,y,w,h);ctx.strokeStyle='#cbaa7e';ctx.lineWidth=2;ctx.strokeRect(x,y,w,h);ctx.fillStyle='#fff9eb';ctx.fillText(label,width/2,y+h/2)});ctx.restore();}
}

// Manual real-time recording in the user's own browser, never a server-side render.
// Returns an object URL and format; the caller triggers the actual download.
export async function recordVideo({lang='en',onProgress=()=>{},signal}) {
  if(!window.MediaRecorder||!HTMLCanvasElement.prototype.captureStream)throw new Error('This browser does not support video recording. Try a recent Chrome or Edge browser.');
  const choices=['video/mp4;codecs=avc1.42E01E,mp4a.40.2','video/webm;codecs=vp9,opus','video/webm;codecs=vp8,opus','video/webm'];
  const mime=choices.find(x=>MediaRecorder.isTypeSupported(x));
  if(!mime)throw new Error('No supported browser video format is available.');
  const ac=new (window.AudioContext||window.webkitAudioContext)();
  let stream,recorder,raf,visibility,sources=[];
  try {
    // Called during the button gesture so browser audio restrictions are satisfied.
    await ac.resume();
    onProgress({phase:'Preparing images and audio',percent:0});
    const imageUrls=[...new Set([...Array.from({length:12},(_,i)=>`/scenes/shot${String(i+1).padStart(2,'0')}.png?v=5`),...coverage.map(c=>`/scenes/${c.image}.png?v=5`),...Object.entries(patches).flatMap(([n,p])=>[`/lips/patches/${n}.png?v=3`,...(p.rounded?[`/lips/patches/${n}-round.png?v=3`]:[])])])];
    const images=new Map(await Promise.all(imageUrls.map(async url=>[url,await image(url)])));
    const buffers=lang==='en'?await Promise.all(Array.from({length:12},async(_,i)=>{const url=`/audio/en-${String(i+1).padStart(2,'0')}.mp3`;const r=await fetch(url);if(!r.ok)throw new Error(`Could not load ${url}`);return ac.decodeAudioData(await r.arrayBuffer());})):[];
    if(signal?.aborted)throw new DOMException('Export cancelled','AbortError');
    const canvas=document.createElement('canvas');canvas.width=width;canvas.height=height;const ctx=canvas.getContext('2d',{alpha:false});if(!ctx)throw new Error('Could not create the video canvas.');
    drawFrame(ctx,images,0,lang);
    const canvasStream=canvas.captureStream(fps),dest=ac.createMediaStreamDestination();
    stream=new MediaStream([...canvasStream.getVideoTracks(),...dest.stream.getAudioTracks()]);
    recorder=new MediaRecorder(stream,{mimeType:mime,videoBitsPerSecond:3500000,audioBitsPerSecond:128000});
    const chunks=[];recorder.ondataavailable=e=>{if(e.data.size)chunks.push(e.data)};
    const result=new Promise((resolve,reject)=>{recorder.onstop=()=>{const blob=new Blob(chunks,{type:recorder.mimeType||mime});if(!blob.size)return reject(new Error('The browser produced an empty recording.'));resolve(blob)};recorder.onerror=e=>reject(e.error||new Error('Browser recording failed.'));});
    recorder.start(1000);
    const start=ac.currentTime+.18;
    buffers.forEach((buffer,i)=>{const s=ac.createBufferSource();s.buffer=buffer;s.connect(dest);s.start(start+cues.en[i].start);sources.push(s)});
    await new Promise((resolve,reject)=>{
      let finished=false;
      const finish=(err)=>{if(finished)return;finished=true;cancelAnimationFrame(raf);signal?.removeEventListener('abort',abort);document.removeEventListener('visibilitychange',visibility);err?reject(err):resolve()};
      const abort=()=>finish(new DOMException('Export cancelled','AbortError'));
      visibility=()=>{if(document.hidden)finish(new Error('The tab was hidden; please keep it open during export.'));};
      signal?.addEventListener('abort',abort,{once:true});document.addEventListener('visibilitychange',visibility);
      const tick=()=>{const t=Math.max(0,ac.currentTime-start);const frame=Math.min(1904,Math.floor(t*fps));drawFrame(ctx,images,frame,lang);onProgress({phase:'Recording in your browser',percent:Math.min(100,Math.floor(t/duration*100))});if(t>=duration)finish();else raf=requestAnimationFrame(tick)};tick();
    });
    recorder.stop();const blob=await result;
    const extension=(recorder.mimeType||mime).startsWith('video/mp4')?'mp4':'webm';
    return {url:URL.createObjectURL(blob),extension,bytes:blob.size};
  } finally {
    if(raf)cancelAnimationFrame(raf);if(visibility)document.removeEventListener('visibilitychange',visibility);
    sources.forEach(s=>{try{s.stop()}catch{}});
    if(recorder&&recorder.state!=='inactive')recorder.stop();
    stream?.getTracks().forEach(t=>t.stop());
    await ac.close().catch(()=>{});
  }
}
