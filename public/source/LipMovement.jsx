import React from 'react';
import {lipPose} from './lipPose';

export function LipMovement({image, frame, lang, cues}) {
  const choice=lipPose(image,frame,lang,cues);
  if(!choice) return null;
  const {patch,path}=choice;
  return <img className="lip-patch" aria-hidden="true" src={path} style={{left:`${patch.left}%`,top:`${patch.top}%`,width:`${patch.width}%`,height:`${patch.height}%`}}/>;
}
