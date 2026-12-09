"""30-second locked-camera afterbloom palette reel, 1080x1920, 30fps.
Editable source; run `python moods/render.py` with Pillow + imageio-ffmpeg.
"""
from pathlib import Path
from functools import lru_cache
from PIL import Image,ImageDraw,ImageFont,ImageOps
import imageio_ffmpeg,math,struct,wave,subprocess,random
R=Path(__file__).resolve().parent; A=R/'assets';W,H=1080,1920;FPS=30
BG='#F8EAE9'; BLACK='#15201C'
PALETTES=[
 dict(id='saas',dark='#10263C',light='#E1EEF2',bright='#27D6DA',names=['Navy','Cloud','Cyan'],brand='nexus',nav='PLATFORM'),
 dict(id='property',dark='#30302D',light='#F0E6D5',bright='#CB7556',names=['Charcoal','Limestone','Terracotta'],brand='HAVEN',nav='HOMES'),
 dict(id='game',dark='#241A3B',light='#E8DFF3',bright='#BFFF45',names=['Deep Violet','Soft Lilac','Neon Lime'],brand='VOIDRUNNER',nav='THE GAME')]
@lru_cache(None)
def font(size,weight='Regular',serif=False):
 f=ImageFont.truetype(str(A/'fonts'/('PlayfairDisplay.ttf' if serif else 'DMSans.ttf')),size);f.set_variation_by_name(weight);return f
def txt(d,xy,s,size,col=BLACK,weight='Regular',serif=False,anchor='lt'):d.text(xy,s,font=font(size,weight,serif),fill=col,anchor=anchor)
def box(d,xy,r,c,outline=None,width=1):d.rounded_rectangle(tuple(int(x) for x in xy),radius=r,fill=c,outline=outline,width=width)
def smooth(v):v=max(0,min(1,v));return v*v*(3-2*v)
def color(c):return tuple(int(c[i:i+2],16) for i in (1,3,5))
def lerp(a,b,t):return tuple(round(a[i]*(1-t)+b[i]*t) for i in range(3))
def cover(file,w,h):
 return ImageOps.fit(Image.open(file).convert('RGB'),(w,h),Image.Resampling.LANCZOS,centering=(.52,.51)).convert('RGBA')

def website(p,muted=False):
 # Original cinematic hero concepts, with type and interface drawn sharply on top.
 kind=p['id'];dark,light,accent=p['dark'],p['light'],p['bright']
 path=A/('saas-photo-2k.jpg' if kind=='saas' else 'game-cinema-muted-2k.jpg' if kind=='game' and muted else kind+'-cinema-2k.jpg')
 img=Image.open(path).convert('RGB');im=ImageOps.fit(img,(916,735),Image.Resampling.LANCZOS,centering=(.78 if kind=='saas' else .62,.50)).convert('RGBA')
 # Deep left-hand tonal scrim keeps large type crisp against changing photography.
 over=Image.new('RGBA',(916,735));od=ImageDraw.Draw(over)
 for x in range(916):
  a=int((200 if kind=='saas' else 225)*(1-smooth((x-260)/410)));od.line((x,0,x,735),fill=(*color(dark),a))
 im.alpha_composite(over);d=ImageDraw.Draw(im)
 txt(d,(38,38),p['brand'],24,'#F7F8F4','Black' if kind!='property' else 'Bold',kind=='property')
 txt(d,(456,44),p['nav']+'    ABOUT    EXPLORE',15,'#F7F8F4','Medium')
 box(d,(751,28,872,68),20,light if muted else accent)
 txt(d,(811,48),'EXPLORE  ↗',14,dark,'Bold',anchor='mm')
 if kind=='saas':
  txt(d,(42,148),'A SMARTER WAY TO WORK',18,light,'Bold')
  txt(d,(39,268),'DATA',92,'#F8F9F5','Black');txt(d,(39,380),'THAT',92,'#F8F9F5','Black')
  txt(d,(39,491),'MOVES.',92,accent,'Black')
  box(d,(591,585,875,689),17,accent)
  txt(d,(611,602),'YOUR NEXT MOVE',15,dark,'Bold');txt(d,(611,629),'Explore the platform  →',22,dark,'Bold')
 elif kind=='property':
  txt(d,(42,145),'PLACES WITH PURPOSE',18,light,'Bold')
  txt(d,(39,260),'A place',86,'#F7F8F4','Regular',True)
  txt(d,(39,367),'to belong.',86,accent,'Regular',True)
  txt(d,(44,500),'Considered homes. Beautiful lives.',19,light,'Medium')
  box(d,(572,573,875,690),14,accent)
  txt(d,(590,592),'FEATURED HOME',15,'#FFFFFF','Bold');txt(d,(590,622),'Explore the collection  →',20,'#FFFFFF','Bold')
 else:
  txt(d,(43,144),'AN ORIGINAL GAME CONCEPT',17,light,'Bold')
  txt(d,(38,260),'BEYOND',82,'#F7F8F4','Black');txt(d,(38,355),'THE',82,'#F7F8F4','Black')
  txt(d,(38,450),'UNKNOWN.',76,light if muted else accent,'Black')
  box(d,(592,580,875,690),14,light if muted else accent)
  txt(d,(612,599),'EXPLORE THE WORLD',15,dark,'Bold');txt(d,(612,631),'Discover the game  →',21,dark,'Bold')
 # Apply round edges to image and layout together.
 mask=Image.new('L',(916,735));ImageDraw.Draw(mask).rounded_rectangle((0,0,915,734),radius=24,fill=255);im.putalpha(mask)
 return im

SITES=[website(p) for p in PALETTES];MUTED=website(PALETTES[2],True)

def make_layout(p,site,highlight=-1,accent_muted=False):
 im=Image.new('RGBA',(W,H),BG);d=ImageDraw.Draw(im)
 txt(d,(83,547),'THE PALETTE',22,'#64776A','Bold')
 for i in range(3):
  x=82+i*305;y=603;col=[p['dark'],p['light'],p['bright']][i]
  if i==2 and accent_muted:col='#C7C9BF'
  box(d,(x,y+6,x+278,y+156),22,'#DFC9C5')
  box(d,(x,y,x+278,y+150),22,col,outline='#CCD8CA' if i==1 else None,width=2)
  if i==highlight:
   box(d,(x-7,y-7,x+285,y+157),26,None,outline=BLACK,width=4)
  txt(d,(x,774),p['names'][i],27,BLACK,'Bold');txt(d,(x,810),[p['dark'],p['light'],p['bright']][i].upper(),24,'#67776D','Medium')
 # Shadow is kept still; browser remains locked through every transition.
 box(d,(77,885,1003,1630),26,'#E4D1CC')
 im.alpha_composite(site,(82,874))
 return im
LAY=[make_layout(p,s) for p,s in zip(PALETTES,SITES)]
MUTE=make_layout(PALETTES[2],MUTED,accent_muted=True)
MUTE1=make_layout(PALETTES[2],MUTED,0,True);MUTE2=make_layout(PALETTES[2],MUTED,1,True)

def pal_for_time(t):
 if t<.75:return 2
 if t<1.55:return 0
 if t<2.35:return 1
 if t<4:return 2
 if t<6:return 0
 if t<8:return 1
 if t<10:return 2
 if t<17:return 3
 if t<23:return 2
 if t<24:return 0
 if t<25:return 1
 return 2
# Keep framing fixed while each concept has a different layout.
SWITCH=[.75,1.55,2.35,4,6,8,10,17,23,24,25]
def get_layout(t):
 idx=pal_for_time(t); current=MUTE if idx==3 else LAY[idx]
 if idx==3:
  if 10.35<t<12.45:current=MUTE1
  elif 13.0<t<15.3:current=MUTE2
 for number,st in enumerate(SWITCH):
  # More visible transitions: staggered swatch slides and masked website reveals.
  duration=.30 if st in (10,17) else .65
  if st<=t<st+duration:
   previous=pal_for_time(st-.001);old=MUTE if previous==3 else LAY[previous]
   u=smooth((t-st)/duration)
   if st in (10,17):return Image.blend(old,current,u)
   im=old.copy();d=ImageDraw.Draw(im)
   # Swatch cards enter individually from the left; labels travel with each tile.
   d.rectangle((75,595,999,845),fill=BG)
   for i in range(3):
    delay=i*.10;part=max(0,min(1,(t-st-delay)/.40));k=smooth(part)
    if part>0:
     x=82+i*305;piece=current.crop((x,596,x+286,844))
     im.alpha_composite(piece,(int(x-62*(1-k)),596))
   # Slide both website compositions through a fixed viewport; alternate direction.
   x0,y0,x1,y1=77,874,1003,1631
   w,h=x1-x0,y1-y0
   old_view=old.crop((x0,y0,x1,y1));new_view=current.crop((x0,y0,x1,y1))
   slot=Image.new('RGBA',(w,h),BG)
   if number%2==0:
    dx=int(w*u)
    if dx<w:slot.alpha_composite(old_view.crop((dx,0,w,h)),(0,0))
    if dx>0:slot.alpha_composite(new_view.crop((0,0,dx,h)),(w-dx,0))
   else:
    dy=int(h*u)
    if dy<h:slot.alpha_composite(old_view.crop((0,dy,w,h)),(0,0))
    if dy>0:slot.alpha_composite(new_view.crop((0,0,w,dy)),(0,h-dy))
   im.alpha_composite(slot,(x0,y0))
   return im
 return current.copy()

def headline(t):
 if t<10:return ('Three industries.','Three moods.')
 if t<17:return ('Two colors','set the mood.')
 if t<23:return ('MAKE IT POP','')
 return ('Three industries.','Three moods.')
def original_frame(n):
 t=n/FPS
 if t>=23:
  im=Image.new('RGBA',(W,H),BG);d=ImageDraw.Draw(im)
  txt(d,(82,283),'PROMPT',152,BLACK,'Black')
  txt(d,(88,477),'Comment for the inspiration link',30,BLACK,'Bold')
  # Three overlapping website concepts slide in on separate beats and hold.
  for i in range(3):
   k=smooth((t-23-i*.14)/.35)
   if k<=0:continue
   thumb=SITES[i].resize((700,562),Image.Resampling.LANCZOS)
   angle=[4,-3,1][i];thumb=thumb.rotate(angle,resample=Image.Resampling.BICUBIC,expand=True)
   x=[130,225,172][i];y=[620,777,940][i]+int((1-k)*150)
   im.alpha_composite(thumb,(x,y))
  d=ImageDraw.Draw(im);txt(d,(540,1580),'Comment PROMPT',49,BLACK,'Black',anchor='mm')
  if t<23.45:
   previous=original_frame(23*FPS-1).convert('RGBA');im=Image.blend(previous,im,smooth((t-23)/.45))
  return im.convert('RGB')
 im=get_layout(t); words=headline(t)
 layer=Image.new('RGBA',(W,H));d=ImageDraw.Draw(layer)
 if words[0]=='MAKE IT POP':txt(d,(82,318),words[0],84,BLACK,'Black')
 else:
  txt(d,(82,295),words[0],75,BLACK,'Bold',True);txt(d,(82,395),words[1],80,BLACK,'Bold',True)
 switch=0 if t<10 else 10 if t<17 else 17
 a=1 if t<10 else smooth((t-switch)/.30);width=int(W*a)
 if width:im.alpha_composite(layer.crop((0,0,width,H)),(0,0))
 d=ImageDraw.Draw(im);d.line((82,1680,998,1680),fill='#DCC6C4',width=2)
 txt(d,(82,1705),'Save this palette',31,BLACK,'Bold');txt(d,(994,1710),'@designerkashishh',26,'#52685C','Bold',anchor='rt')
 return im.convert('RGB')

def frame(n):
 # Shorter edits remove dead air while keeping each spoken line with its visual.
 t=n/FPS
 source=t if t<9.4 else t+.6 if t<15.4 else t+1.6 if t<20.8 else t+2.2
 return original_frame(round(source*FPS))

def audio(path):
 rate=48000;data=[0.]*(30*rate);rng=random.Random(3)
 def hit(t,freq,vol,decay=.04):
  for i in range(int(rate*.20)):
   pos=int(t*rate)+i
   if pos>=len(data):break
   x=i/rate;data[pos]+=vol*math.exp(-x/decay)*math.sin(2*math.pi*freq*x)
 # Low understated percussion as bed.
 for i in range(60):hit(i*.5+.05,105,.018,.035)
 for t in SWITCH:
  hit(t,800,.105 if t!=17 else .22,.03);hit(t,130 if t!=17 else 95,.06 if t!=17 else .12,.06)
 with wave.open(str(path),'wb') as w:
  w.setparams((1,2,rate,len(data),'NONE','not compressed'));w.writeframes(b''.join(struct.pack('<h',int(max(-1,min(1,a))*32767)) for a in data))

def render():
 out=R/'output/three-industries-cinematic-2k.mp4';out.parent.mkdir(exist_ok=True)
 cmd=[imageio_ffmpeg.get_ffmpeg_exe(),'-y','-hide_banner','-loglevel','warning','-f','rawvideo','-pix_fmt','rgb24','-s','1080x1920','-r','30','-i','pipe:0']
 for i in range(1,6):cmd+=['-i',str(A/('voice-05-prompt.wav' if i==5 else f'voice-{i:02}.wav'))]
 starts=[80,4100,9400,15400,20900];speeds=[1.24,1,1,1,1];filters=[]
 for i,(delay,tempo) in enumerate(zip(starts,speeds),1):filters.append(f'[{i}:a]atempo={tempo},adelay={delay}:all=1[v{i}]')
 filters.append(''.join(f'[v{i}]' for i in range(1,6))+'amix=inputs=5:normalize=0,alimiter=limit=0.95,apad,atrim=duration=24.8[a]')
 cmd+=['-filter_complex',';'.join(filters),'-map','0:v:0','-map','[a]','-vf','scale=2160:3840:flags=lanczos','-c:v','libx264','-preset','veryfast','-crf','17','-pix_fmt','yuv420p','-c:a','aac','-b:a','192k','-movflags','+faststart','-t','24.8','-threads','2',str(out)]
 proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
 try:
  for n in range(744):
   proc.stdin.write(frame(n).tobytes())
   if n%150==0:print(f'{n}/744 frames',flush=True)
  proc.stdin.close();status=proc.wait()
  if status:raise RuntimeError('ffmpeg failed '+str(status))
 except Exception:
  proc.kill();proc.wait();out.unlink(missing_ok=True);raise
 print('Finished',out,flush=True)
if __name__=='__main__':render()
