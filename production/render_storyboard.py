"""Render the English or Hinglish storyboard preview to a standalone MP4.
Streams frames directly to ffmpeg; no frame sequence or image dump is created.
Requires Pillow and imageio-ffmpeg in the local Python environment.
"""
import argparse, json, math, re, subprocess, sys
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import imageio_ffmpeg

parser=argparse.ArgumentParser(description='Render a narrated storyboard preview')
parser.add_argument('--language',choices=('en','hi'),default='en',help='en: English; hi: Hinglish')
LANG=parser.parse_args().language
W,H,FPS=720,1280,30
EN_BOUNDARIES=[0,5.2,8.6,14.6,19.6,24.2,32.6,39,44,49.4,54.8,57.2,63.5]
SPEAKERS=['Gary','Leo','Gary','Leo','Gary','Leo','Gary','Leo','Gary','Leo','Gary','Leo']
ROOT=Path(__file__).resolve().parent.parent
P=ROOT/'public'
BOUNDARIES=json.loads((ROOT/'src/hi-boundaries.json').read_text()) if LANG=='hi' else EN_BOUNDARIES
DURATION=BOUNDARIES[-1]
cues=json.loads((ROOT/'src/timing.json').read_text())[LANG]
coverage=json.loads((ROOT/'production/coverage.json').read_text())['intervals']
patches=json.loads((ROOT/'src/lip-patches.json').read_text())
phones=json.loads((ROOT/'src/english-phones.json').read_text())
durations=json.loads((ROOT/'src'/('hi-audio-durations.json' if LANG=='hi' else 'audio-durations.json')).read_text())
hi_envelopes=json.loads((ROOT/'src/hi-envelopes.json').read_text()) if LANG=='hi' else None
rounded={'OW','UW','UH','W','AW','R'}
opened={'AA','AE','AH','AO','AY','EH','ER','EY','IH','IY','OY','F','V','TH','DH','S','Z','SH','ZH','CH','JH','L','Y'}
def load_font(size):
 for path in ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
              'C:/Windows/Fonts/arialbd.ttf',
              '/System/Library/Fonts/Supplemental/Arial Bold.ttf'):
  if Path(path).is_file(): return ImageFont.truetype(path,size)
 return ImageFont.load_default(size=size)
textfont=load_font(30);smallfont=load_font(21);pollfont=load_font(29)

def scene_at(frame):
 t=frame/FPS
 shot=next((i for i in range(12) if BOUNDARIES[i]<=t<BOUNDARIES[i+1]),11)
 if LANG=='hi':
  progress=min(1,max(0,(t-BOUNDARIES[shot])/(BOUNDARIES[shot+1]-BOUNDARIES[shot])))
  t=math.floor((EN_BOUNDARIES[shot]+progress*(EN_BOUNDARIES[shot+1]-EN_BOUNDARIES[shot]))*FPS)/FPS
 cut=next((c for c in coverage if c['start']<=t<c['end']),None)
 return shot,cut['image'] if cut else f'shot{shot+1:02}'

def lip_at(name,frame):
 t=frame/FPS;patch=patches.get(name)
 if not patch:return None
 index=next((i for i,c in enumerate(cues) if c['start']<=t<c['start']+durations[i]),None)
 pose='closed'
 if index is not None and patch['speaker']==cues[index]['speaker']:
  local=t-cues[index]['start']
  if LANG=='hi':
   sample=max(0,math.floor(local*FPS));vals=hi_envelopes[index]
   if sample<len(vals) and vals[sample]>.2:pose='open'
  else:
   phone=next((p['phone'] for p in phones[index] if p['start']<=local+1/60<p['end']),None)
   if phone in rounded:pose='rounded'
   elif phone in opened:pose='open'
 if pose=='rounded' and not patch.get('rounded'):pose='open'
 if (patch['shape']=='closed' and pose=='open') or (patch['shape']=='open' and pose=='closed'):return None
 return name+'-round' if pose=='rounded' else name

def frame_geometry(name,shot):
 p=patches.get(name)
 if name=='insert02' or not p or p['speaker']!=SPEAKERS[shot]:return None
 x=p['left']+p['width']/2;y=p['top']+p['height']/2-6;scale=1.45
 clamp=lambda v:min(0,max(100*(1-scale),v))
 return round(W*clamp(50-scale*x)/100),round(H*clamp(38-scale*y)/100),scale

@lru_cache(maxsize=128)
def base_image(name,shot,lip):
 img=Image.open(P/'scenes'/f'{name}.png').convert('RGB')
 scale=max(W/img.width,H/img.height);size=(round(img.width*scale),round(img.height*scale));img=img.resize(size,Image.Resampling.LANCZOS)
 scene=Image.new('RGB',(W,H),(48,42,36));scene.paste(img,((W-size[0])//2,(H-size[1])//2))
 if lip:
  a=patches[name]; overlay=Image.open(P/'lips'/'patches'/f'{lip}.png').convert('RGBA')
  overlay=overlay.resize((round(W*a['width']/100),round(H*a['height']/100)),Image.Resampling.LANCZOS)
  scene.paste(overlay,(round(W*a['left']/100),round(H*a['top']/100)),overlay)
 geo=frame_geometry(name,shot)
 if geo:
  x,y,s=geo;scene=scene.resize((round(W*s),round(H*s)),Image.Resampling.LANCZOS);scene=scene.crop((-x,-y,W-x,H-y))
 scene=scene.convert('RGBA');shade=Image.new('RGBA',(1,H));pixels=shade.load()
 for y in range(H):pixels[0,y]=(0,0,0,round(166*max(0,(y-H*.65)/(H*.35))))
 scene.alpha_composite(shade.resize((W,H)));return scene.convert('RGB')

def wrap(draw,text,font,max_width):
 out=[];line=''
 for word in text.split():
  test=(line+' '+word).strip()
  if line and draw.textlength(test,font=font)>max_width:out.append(line);line=word
  else:line=test
 if line:out.append(line)
 return out

@lru_cache(maxsize=256)
def final_image(name,shot,lip,cue_index):
 img=base_image(name,shot,lip).copy();draw=ImageDraw.Draw(img)
 if cue_index is not None:
  c=cues[cue_index]; lines=wrap(draw,c['text'],textfont,W*.84);last_y=H*.925;first_y=last_y-(len(lines)-1)*38
  draw.text((W/2,first_y-34),c['speaker'].upper(),font=smallfont,fill='#f4c58a',anchor='mm',stroke_width=2,stroke_fill='#131513')
  for i,line in enumerate(lines):draw.text((W/2,first_y+i*38),line,font=textfont,fill='#fff9eb',anchor='mm',stroke_width=3,stroke_fill='#131513')
 if shot==11:
  for i,label in enumerate(['BAS NIKAL JATA','FINE SAHI THA'] if LANG=='hi' else ['JUST WALK AWAY','TAX HIM $50']):
   x=round(W*.09);y=round(H*(.30+i*.055));w=round(W*.82);h=53
   draw.rectangle((x,y,x+w,y+h),fill='#18261e',outline='#cbaa7e',width=2);draw.text((W/2,y+h/2),label,font=pollfont,fill='#fff9eb',anchor='mm')
 return img.tobytes()

def main():
 output=ROOT/'deliverables'/('balcony-storyboard-hinglish.mp4' if LANG=='hi' else 'balcony-storyboard-english.mp4');output.parent.mkdir(exist_ok=True)
 exe=imageio_ffmpeg.get_ffmpeg_exe();cmd=[exe,'-y','-hide_banner','-loglevel','warning','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(FPS),'-i','pipe:0']
 for i in range(12):cmd+=['-i',str(P/'audio'/f'{LANG}-{i+1:02}.mp3')]
 filters=[]
 for i,c in enumerate(cues):filters.append(f'[{i+1}:a]adelay={round(c["start"]*1000)}:all=1[a{i}]')
 filters.append(''.join(f'[a{i}]' for i in range(12))+f'amix=inputs=12:duration=longest:normalize=0,apad,atrim=duration={DURATION}[mix]')
 cmd+=['-filter_complex',';'.join(filters),'-map','0:v:0','-map','[mix]','-c:v','libx264','-preset','veryfast','-crf','23','-pix_fmt','yuv420p','-c:a','aac','-b:a','128k','-movflags','+faststart','-t',str(DURATION),'-threads','2',str(output)]
 print(f'Encoding {LANG} storyboard to',output,flush=True)
 proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
 try:
  for frame in range(round(DURATION*FPS)):
   t=frame/FPS;shot,name=scene_at(frame);lip=lip_at(name,frame);cue=next((i for i,c in enumerate(cues) if c['start']<=t<c['end']),None)
   proc.stdin.write(final_image(name,shot,lip,cue))
   if frame%300==0:print(f'Frame {frame}/{round(DURATION*FPS)}',flush=True)
  proc.stdin.close();code=proc.wait()
  if code:raise RuntimeError(f'ffmpeg exited {code}')
 except Exception:
  proc.kill();proc.wait();output.unlink(missing_ok=True);raise
 print('Done:',output,'bytes',output.stat().st_size,flush=True)
if __name__=='__main__':main()
