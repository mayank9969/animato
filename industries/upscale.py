"""FSRCNN super-resolution for all generated source imagery, then downsample to 2048px wide.
Requires opencv-contrib-python-headless==4.11.0.86 and numpy. Model is from
Saafke/FSRCNN_Tensorflow, Apache 2.0; license in assets/FSRCNN-LICENSE.txt.
"""
from pathlib import Path
import cv2
A=Path(__file__).resolve().parent/'assets'
cv2.setNumThreads(2)
sr=cv2.dnn_superres.DnnSuperResImpl_create();sr.readModel(str(A/'FSRCNN_x4.pb'));sr.setModel('fsrcnn',4)
for name in ('saas','property','game','game-muted'):
 im=cv2.imread(str(A/(name+'.png')))
 if im is None: raise ValueError('Missing '+name)
 enhanced=sr.upsample(im); target=2048; h=round(enhanced.shape[0]*target/enhanced.shape[1])
 enhanced=cv2.resize(enhanced,(target,h),interpolation=cv2.INTER_AREA)
 if not cv2.imwrite(str(A/(name+'-2k.jpg')),enhanced,[cv2.IMWRITE_JPEG_QUALITY,96]):raise RuntimeError('Save failed')
 print(name, enhanced.shape, flush=True)
