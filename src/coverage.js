// Provisional 30 fps still-image edit. Holds are stable throughout each line;
// inserts only appear where they provide story information.
export const coverage = [
  {start:3.1,end:4.7,image:'laptop-detail-clean',label:'Laptop • threat'},
  {start:5.2,end:8.6,image:'insert02',label:'Leo • challenge'},
  {start:15.0,end:16.7,image:'insert02',label:'Leo • car question'},
  {start:16.7,end:18.5,image:'insert04',label:'Key fob • button'},
  {start:21.5,end:23.1,image:'repair-car',label:'Car • open roof'},
];
export function imageAt(frame, shot) {
  const t=frame/30;
  const cut=coverage.find(c=>t>=c.start&&t<c.end);
  return {image:cut?.image ?? `shot${String(shot+1).padStart(2,'0')}`, label:cut?.label??'Master shot'};
}
