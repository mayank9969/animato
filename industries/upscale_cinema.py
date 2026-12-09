"""Create 2048px-wide FSRCNN upscaled cinematic image assets (OpenCV 4.11)."""
from pathlib import Path
import cv2
import numpy as np
A=Path(__file__).resolve().parent/'assets';cv2.setNumThreads(2)
sr=cv2.dnn_superres.DnnSuperResImpl_create();sr.readModel(str(A/'FSRCNN_x4.pb'));sr.setModel('fsrcnn',4)
for name in ('saas-cinema','saas-photo','property-cinema','game-cinema'):
 im=cv2.imread(str(A/(name+'.png')))
 if im is None:raise ValueError(name)
 up=sr.upsample(im);up=cv2.resize(up,(2048,round(up.shape[0]*2048/up.shape[1])),interpolation=cv2.INTER_AREA)
 cv2.imwrite(str(A/(name+'-2k.jpg')),up,[cv2.IMWRITE_JPEG_QUALITY,96])
 if name=='game-cinema':
  hsv=cv2.cvtColor(up,cv2.COLOR_BGR2HSV);mask=(hsv[:,:,0]>=25)&(hsv[:,:,0]<=90)&(hsv[:,:,1]>65)
  hsv[:,:,1][mask]=(hsv[:,:,1][mask]*.04).astype('uint8')
  cv2.imwrite(str(A/'game-cinema-muted-2k.jpg'),cv2.cvtColor(hsv,cv2.COLOR_HSV2BGR),[cv2.IMWRITE_JPEG_QUALITY,96])
 print(name,up.shape,flush=True)
