"""Regenerate localized, feathered lip replacements from the illustrations.
Coordinates are source-image pixels in the common 768x1376 portrait frame.
"""
from PIL import Image, ImageDraw, ImageFilter
from pathlib import Path
import json
# image: (speaker, center x, center y, patch width, patch height, edited shape)
config = {
 'shot01':('Gary',489,452,78,54,'open'),
 'shot02':('Leo',129,341,75,48,'open'),
 'shot03':('Gary',560,468,95,65,'open'),
 'shot04':('Leo',147,352,70,50,'open'),
 'shot05':('Gary',548,468,115,92,'closed'),
 'shot07':('Gary',610,532,115,90,'closed'),
 'shot11':('Gary',502,452,105,88,'closed'),
 'shot12':('Leo',192,421,65,45,'open'),
 'shot06':('Leo',193,350,80,52,'open'),
 'shot08':('Leo',172,371,85,56,'closed'),
 'shot09':('Gary',493,452,78,55,'open'),
 'shot10':('Leo',149,350,70,48,'open'),
 'insert02':('Leo',330,472,125,75,'open'),
}
result={}
for image,(speaker,x,y,w,h,shape) in config.items():
 source=Image.open(f'public/lips/{image}-open.png').convert('RGBA')
 left,top=x-w//2,y-h//2
 crop=source.crop((left,top,left+w,top+h))
 mask=Image.new('L',(w,h),0); d=ImageDraw.Draw(mask);d.ellipse((3,3,w-4,h-4),fill=255);mask=mask.filter(ImageFilter.GaussianBlur(5));crop.putalpha(mask)
 path=Path(f'public/lips/patches/{image}.png');crop.save(path)
 result[image]={'speaker':speaker,'left':left/768*100,'top':top/1376*100,'width':w/768*100,'height':h/1376*100,'shape':shape}
 rounded_path=Path(f'public/lips/{image}-round.png')
 if rounded_path.exists():
  rounded=Image.open(rounded_path).convert('RGBA').crop((left,top,left+w,top+h))
  rounded.putalpha(mask)
  rounded.save(f'public/lips/patches/{image}-round.png')
  result[image]['rounded']=True
Path('src/lip-patches.json').write_text(json.dumps(result,indent=2)+'\n')
