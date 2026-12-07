import { writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [writerRoot, output] = process.argv.slice(2);
const { createRiv } = await import(pathToFileURL(resolve(writerRoot, 'src/rivWriter.ts')));
const { importSvg } = await import(pathToFileURL(resolve(writerRoot, 'src/svgImport.ts')));

const colors = { ink: '#a46b4c', cream: '#fff3e5', light: '#fff9f0', blush: '#f6ad98',
    ear: '#f9dacb', chair: '#e8a47e', desk: '#f7c8a9', paper: '#fffaf4', pencil: '#f7c255' };
const leftShoulder = [81, 96];
const rightShoulder = [125, 98];
const wristLeft = [77,106];
const wristRight = [134,109];
function armPose([sx,sy], [wx,wy]) {
    return { rotation: Math.atan2(wy-sy,wx-sx) * 180 / Math.PI, scaleX: Math.hypot(wx-sx,wy-sy) / 20 };
}
const groups = [
    {id:'body',x:104,y:101}, {id:'head',x:102,y:65},
    {id:'leftEarPose',parent:'head',x:-41,y:2}, {id:'rightEarPose',parent:'head',x:39,y:3},
    {id:'leftEar',parent:'leftEarPose',x:0,y:0}, {id:'rightEar',parent:'rightEarPose',x:0,y:0}, {id:'eyes',parent:'head',x:0,y:0},
    {id:'sheet',x:111,y:116},
    {id:'leftArm',x:leftShoulder[0],y:leftShoulder[1],...armPose(leftShoulder,wristLeft)},
    {id:'rightArm',x:rightShoulder[0],y:rightShoulder[1],...armPose(rightShoulder,wristRight)},
    {id:'leftHand',x:wristLeft[0],y:wristLeft[1]}, {id:'rightHand',x:wristRight[0],y:wristRight[1]},
    {id:'pencil',parent:'leftHand',x:1,y:0,rotation:-22}, {id:'binLid',x:169,y:122},
    {id:'spark',x:149,y:25,opacity:0}, {id:'paperBall',x:112,y:103,opacity:0},
    {id:'mug',x:103,y:112,opacity:0}, {id:'steam',parent:'mug',x:0,y:0,opacity:0},
    {id:'headphones',parent:'head',x:0,y:0,opacity:0},
    {id:'notePink',x:36,y:42,opacity:0}, {id:'noteGold',x:168,y:46,opacity:0},
    {id:'laptop',x:107,y:112,opacity:0},
    {id:'book',x:104,y:108,opacity:0}, {id:'bookPage',parent:'book',x:0,y:0,opacity:0}
];
const shapes = [];
const stroke = (color = colors.ink, thickness = 2.2) => ({color,thickness,cap:'round',join:'round'});
function ellipse(id,parent,x,y,width,height,color,outlined=false,rotation=0) {
    shapes.push({id,parent,type:'ellipse',x,y,width,height,rotation,fill:{color},...(outlined?{stroke:stroke()}:{} )});
}
function rect(id,parent,x,y,width,height,radius,color,outlined=false,rotation=0) {
    shapes.push({id,parent,type:'rect',x,y,width,height,cornerRadius:radius,rotation,fill:{color},...(outlined?{stroke:stroke()}:{} )});
}
function path(id,parent,d,fill='none',outline=colors.ink,thickness=2.2) {
    const imported=importSvg(`<svg viewBox="0 0 200 155"><path id="${id}" d="${d}" fill="${fill}" stroke="${outline}" stroke-width="${thickness}" stroke-linecap="round" stroke-linejoin="round"/></svg>`);
    for (const shape of imported.shapes) shapes.push({...shape,id,parent});
}

ellipse('shadow',undefined,107,145,154,12,'#215c4033');
rect('chair','body',0,22,54,47,13,colors.chair,true);
ellipse('bodyWool','body',0,0,71,50,colors.cream,true);
path('left','leftEar','M 2 -10 C -7 -13 -25 -5 -23 7 C -22 14 -12 17 -3 10 C 3 4 5 -2 2 -10 Z',colors.ear);
path('right','rightEar','M -2 -11 C 9 -13 25 -6 23 6 C 22 13 13 16 4 9 C -1 5 -4 -1 -2 -11 Z',colors.ear);
path('wool','head','M -44 2 C -49 -7 -45 -18 -36 -20 C -38 -30 -27 -37 -18 -33 C -13 -43 3 -45 10 -36 C 20 -41 32 -34 32 -26 C 43 -24 46 -14 43 -8 C 52 0 48 10 42 14 C 43 23 33 29 26 26 C 20 36 8 36 1 32 C -8 39 -19 33 -24 28 C -35 31 -41 24 -40 18 C -49 16 -51 8 -44 2 Z', colors.light);
path('tuft','head','M -15 -25 C -16 -16 -4 -12 1 -19 C 6 -11 17 -16 17 -24','none','#f3d5bf',3.0);
for (const [side, x] of [['Left', -27],['Right', 26]]) {
    ellipse(`cheekHalo${side}`,'head',x,13,25,18,'#45efaa96');
    ellipse(`cheekCenter${side}`,'head',x,13,20,13,'#63f7ae9a');
    path(`cheekLine1${side}`,'head',`M ${x-4} 14 l 1.6 -2.7`,'none','#d99a87',1.2);
    path(`cheekLine2${side}`,'head',`M ${x+1} 14 l 1.6 -2.7`,'none','#d99a87',1.2);
}
ellipse('eyeLeft','eyes',-15,4,8.4,8.8,'#74432e');
ellipse('eyeRight','eyes',15,4,8.4,8.8,'#74432e');
ellipse('shineLeft','eyes',-16.8,2.5,2.4,2.2,'#fff4e6');
ellipse('shineRight','eyes',13.3,2.5,2.4,2.2,'#fff4e6');
ellipse('nose','head',0,11.1,5.1,3.2,'#ed9e85');
path('mouth','head','M -5.8 14 Q -2.9 18.5 0 13.2 Q 2.9 18.5 5.8 14','none','#a86749',1.9);
rect('deskFront',undefined,97,136,136,16,5,colors.chair,true);
path('deskTop',undefined,'M 34 109 L 146 109 Q 159 109 166 125 L 173 133 L 23 133 Q 19 132 24 123 Z',colors.desk);
path('notepaper','sheet','M -25 -12 L 25 -12 L 32 15 L -31 15 Z',colors.paper,'#c2947d',1.5);
for (const [index, y] of [1,6,11].entries()) {
    shapes.push({id:`ink${index}`,parent:'sheet',type:'polygon',x:0,y,closed:false,
        points:[{x:-16,y:0},{x:5,y:-0.6},{x:15,y:0}],stroke:{...stroke('#c5a496',1.2),trim:{start:0,end:0}}});
}
path('mugHandle','mug','M 12 -3 C 27 -10 27 9 13 9','#f7c4c2',colors.ink,1.5);
path('mugBody','mug','M -15 -9 L 15 -9 L 13 10 Q 0 19 -13 10 Z','#f5b4b4',colors.ink,1.7);
ellipse('mugRim','mug',0,-9,30,8,'#ffe5cf',true);
ellipse('tea','mug',0,-8,23,3.5,'#bd8459');
path('mugPrint','mug','M -4 5 Q -5 0 0 2 Q 5 0 4 5 Q 1 9 0 9 Q -2 8 -4 5 Z','#fff4ea','#fff4ea',0.4);
path('steamTrail','steam','M -5 -14 C -14 -23 3 -24 -5 -35 M 5 -16 C 1 -22 14 -28 8 -35','none','#cc9a84',1.5);
path('headband','headphones','M -46 -1 C -46 -59 43 -61 46 -2','none','#a46b64',7);
path('bandCushion','headphones','M -46 -1 C -46 -59 43 -61 46 -2','none','#eab4b9',4.1);
for (const [side,x,tilt] of [['Left',-46,13],['Right',46,-13]]) {
    ellipse(`headphone${side}`,'headphones',x,3,20,29,'#bca8c5',true,tilt);
    ellipse(`headphonePad${side}`,'headphones',x+(x<0?-2:2),3,13,22,'#f9c1c3',false,tilt);
}
path('musicPink','notePink','M 0 0 L 3 -13 Q 10 -13 12 -8 M 0 -1 C -1 -5 -9 -2 -8 2 C -7 5 -1 4 0 -1 Z','#e59aaa','#e59aaa',2.0);
path('musicGold','noteGold','M 0 0 L 0 -12 Q 7 -12 9 -7 M 0 -1 C -1 -5 -8 -3 -8 1 C -7 5 -1 4 0 -1 Z','#eeb652','#eeb652',2.0);
path('computerDeck','laptop','M -31 9 L 21 7 L 35 12 Q 35 16 29 17 L -23 18 Z','#b5a5c4','#8e738d',1.5);
path('computerCover','laptop','M -29 14 L -38 -15 Q -39 -19 -34 -19 L 11 -19 Q 16 -19 17 -14 L 24 14 Z','#c8adc8','#8e738d',1.8);
ellipse('computerPaw','laptop',-7,-2,9,6,'#fbd2cc');
ellipse('computerToe1','laptop',-13,-7,3.6,3.6,'#fbd2cc');
ellipse('computerToe2','laptop',-8,-9,3.8,3.8,'#fbd2cc');
ellipse('computerToe3','laptop',-3,-7,3.6,3.6,'#fbd2cc');
path('bookLeaves','book','M -27 -16 Q -11 -20 0 -10 Q 14 -23 28 -18 L 30 5 L 1 16 L -28 6 Z','#fff8ed','#b38469',1.5);
path('bookCover','book','M -31 -11 Q -13 -13 0 -5 Q 14 -16 31 -13 L 30 14 Q 13 17 0 23 Q -17 17 -31 16 Z','#efbc86','#a46b4c',1.7);
path('bookSpine','book','M 0 -5 L 0 22 M 5 -6 L 5 20','none','#c18d67',1.1);
path('bookEmblem','book','M 13 0 L 24 -3 M 15 3 L 22 1','none','#fff0d3',1.2);
path('turningPage','bookPage','M 0 -6 Q 13 -21 25 -22 L 26 -3 Q 11 -2 0 11 Z','#fff8ed','#b38469',1.1);
for (const id of ['leftArm','rightArm']) {
    path(`${id}Sleeve`,id,'M -3 -3.8 Q 8 -4.8 22 -3 L 22 3 Q 9 4.8 -3 3.8 Q -6 0 -3 -3.8 Z', colors.cream, colors.ink, 1.5);
}
rect('pencilBody','pencil',0,0,26,7,3,colors.pencil,true);
path('pencilLead','pencil','M 12 -3 L 21 0 L 12 3 Z',colors.cream,colors.ink,1.4);
ellipse('handLeft','leftHand',0,0,17.5,14.5,colors.cream,true);
ellipse('handRight','rightHand',0,0,18,15,colors.cream,true);
path('bin',undefined,'M 154 122 L 184 122 L 180 145 Q 169 150 158 145 Z','#d9beaa',colors.ink,1.7);
for (const x of [160,166,172,178]) path(`rib${x}`,undefined,`M ${x} 126 L ${169+(x-169)*0.65} 143`,'none','#b48b75',1.3);
ellipse('binOpening','binLid',0,0,31,10,'#f0d9c7',true);
path('fly','paperBall','M -8 -5 L 5 -6 L 9 4 L -4 8 Z',colors.paper,'#ba8f79',1.2);
path('glint','spark','M -9 1 L -15 -3 M 0 -7 L -1 -14 M 9 -3 L 14 -7','none',colors.pencil,3);

const track = (target,property,points) => ({target,property,keyframes:points.map(([frame,value,easing='ease-in-out'])=>({frame,value,easing}))});
function connectedArm(side, shoulder, poses) {
    const dense = [];
    // Wrist coordinates and arm pose share the same eased trajectory. Small, linear samples
    // keep the long axis of the sleeve attached even when a stroke sharply changes direction.
    for (let i = 1; i < poses.length; i++) {
        const [start,x0,y0] = poses[i-1];
        const [end,x1,y1] = poses[i];
        for (let frame = start; frame < end; frame++) {
            const t = (frame-start)/(end-start);
            const ease = t*t*(3-2*t);
            dense.push([frame,x0+(x1-x0)*ease,y0+(y1-y0)*ease]);
        }
    }
    dense.push(poses.at(-1));
    const sampled = dense.map(([frame,x,y]) => [frame,x,y,armPose(shoulder,[x,y])]);
    const unwrap = [];
    for (const [, , , pose] of sampled) {
        let angle = pose.rotation;
        while (unwrap.length && angle-unwrap.at(-1) > 180) angle -= 360;
        while (unwrap.length && angle-unwrap.at(-1) < -180) angle += 360;
        unwrap.push(angle);
    }
    return [
        track(`${side}Hand`,'x',sampled.map(([frame,x])=>[frame,x,'linear'])),
        track(`${side}Hand`,'y',sampled.map(([frame,,y])=>[frame,y,'linear'])),
        track(`${side}Arm`,'rotation',sampled.map(([frame],i)=>[frame,unwrap[i],'linear'])),
        track(`${side}Arm`,'scaleX',sampled.map(([frame,,,pose])=>[frame,pose.scaleX,'linear']))
    ];
}
const scene = {artboard:{name:'Note Sheep',width:200,height:155},groups,shapes,animations:[]};
function animation(name,duration,tracks,loop='oneShot') { scene.animations.push({name,duration,fps:60,loop,tracks}); }
animation('Idle',168,[
    track('head','x',[[0,102]]),track('head','rotation',[[0,0]]),
    track('head','y',[[0,65],[72,62.4],[168,65]]),track('leftEar','rotation',[[0,0],[72,-4],[168,0]]),
    track('rightEar','rotation',[[0,0],[72,4],[168,0]]),track('eyes','scaleY',[[0,1]]),
    ...['sheet','pencil'].map(node=>track(node,'opacity',[[0,1]])),
    ...['paperBall','spark','mug','steam','headphones','notePink','noteGold','laptop','book','bookPage']
        .map(node=>track(node,'opacity',[[0,0]]))
],'loop');
animation('Write',48,[
    track('head','rotation',[[0,0],[8,9],[35,8],[48,0]]),track('head','y',[[0,65],[10,72],[35,70],[48,65]]),
    track('leftEar','rotation',[[0,0],[9,16],[23,6],[48,0]]),
    ...connectedArm('left',leftShoulder,[[0,77,106],[8,84,108],[16,104,111],[23,92,112],[31,110,115],[42,102,117],[48,77,106]]),
    track('pencil','rotation',[[0,-22],[7,38],[16,28],[24,43],[36,34],[48,-22]]),
    track('ink0','trimEnd',[[0,0],[8,0],[17,1],[48,1]]),track('ink1','trimEnd',[[0,0],[19,0],[31,1],[48,1]]),
    track('ink2','trimEnd',[[0,0],[30,0],[44,1],[48,1]])
]);
animation('Discard',51,[
    track('head','rotation',[[0,0],[8,-8],[26,16],[51,0]]),track('head','x',[[0,102],[8,97],[25,109],[51,102]]),
    ...connectedArm('right',rightShoulder,[[0,134,109],[9,120,102],[23,147,86],[39,137,113],[51,134,109]]),
    track('sheet','opacity',[[0,1],[11,1],[16,0],[47,0],[51,1]]),
    track('paperBall','opacity',[[0,0],[10,0],[14,1],[34,1],[39,0],[51,0]]),
    track('paperBall','x',[[0,111],[12,111],[22,141],[31,165],[38,169],[51,169]]),
    track('paperBall','y',[[0,111],[12,106],[22,79],[31,91],[38,130],[51,133]]),
    track('paperBall','rotation',[[0,0],[14,-15],[25,116],[36,235],[51,255]]),
    track('paperBall','scaleX',[[0,1],[21,0.91],[32,0.65],[38,0.32],[51,0.22]]),
    track('paperBall','scaleY',[[0,1],[21,0.91],[32,0.65],[38,0.32],[51,0.22]]),
    track('binLid','y',[[0,122],[28,122],[34,114],[43,124],[51,122]]),track('binLid','rotation',[[0,0],[32,25],[43,-7],[51,0]])
]);
animation('Recover',49,[
    track('sheet','opacity',[[0,0],[31,0],[44,1],[49,1]]),
    track('paperBall','opacity',[[0,0],[8,1],[33,1],[46,0],[49,0]]),
    track('paperBall','x',[[0,168],[13,164],[27,136],[39,111],[49,111]]),
    track('paperBall','y',[[0,130],[13,93],[25,70],[39,111],[49,111]]),
    track('paperBall','rotation',[[0,220],[20,110],[41,0],[49,0]]),
    track('paperBall','scaleX',[[0,0.45],[33,1]]),track('paperBall','scaleY',[[0,0.45],[33,1]]),
    ...connectedArm('right',rightShoulder,[[0,134,109],[25,143,90],[40,135,107],[49,134,109]]),track('head','rotation',[[0,0],[20,-10],[39,6],[49,0]])
]);
animation('Wake',42,[
    track('head','y',[[0,65],[9,53],[23,69],[42,65]]),track('head','rotation',[[0,0],[10,-9],[24,6],[42,0]]),
    track('leftEar','rotation',[[0,0],[12,-25],[24,10],[42,0]]),track('rightEar','rotation',[[0,0],[12,28],[24,-9],[42,0]]),
    track('eyes','scaleY',[[0,1],[9,0.12],[24,0.12],[31,1],[42,1]]),track('spark','opacity',[[0,0],[10,1],[25,1],[42,0]])
]);
animation('Blink',49,[
    track('eyes','scaleY',[[0,1],[10,1],[15,0.12],[21,1],[28,1],[32,0.12],[39,1],[49,1]]),
    track('head','rotation',[[0,0],[24,-6],[49,0]])
]);
function propTracks(prop,duration,visible=12) {
    return [
        track(prop,'opacity',[[0,0],[visible,1],[duration-10,1],[duration,0]]),
        ...['sheet','pencil'].map(node=>track(node,'opacity',[[0,1],[visible,0],[duration-10,0],[duration,1]]))
    ];
}
animation('Tea',147,[
    ...propTracks('mug',147),
    track('mug','y',[[0,112],[28,109],[53,91],[83,91],[106,111],[147,112]]),
    track('mug','rotation',[[0,0],[34,0],[54,-9],[82,-9],[108,0]]),
    track('steam','opacity',[[0,0],[18,0.85],[45,0],[95,0],[110,0.85],[141,0]]),
    track('steam','y',[[0,4],[45,-5],[95,4],[140,-6]]),
    track('eyes','scaleY',[[0,1],[44,1],[55,0.22],[84,0.22],[104,1],[147,1]]),
    ...connectedArm('left',leftShoulder,[[0,77,106],[28,87,108],[53,88,92],[83,88,92],[106,87,110],[147,77,106]]),
    ...connectedArm('right',rightShoulder,[[0,134,109],[28,119,109],[53,119,89],[83,119,89],[106,119,111],[147,134,109]])
]);
animation('Music',166,[
    ...propTracks('headphones',166,14),
    track('head','rotation',[[0,0],[24,-9],[47,8],[69,-8],[93,8],[117,-7],[143,6],[166,0]]),
    track('head','y',[[0,65],[24,59],[47,63],[69,59],[93,63],[117,59],[143,62],[166,65]]),
    track('eyes','scaleY',[[0,1],[31,1],[42,0.18],[130,0.18],[154,1],[166,1]]),
    track('notePink','opacity',[[0,0],[20,0],[38,1],[85,0],[107,0],[120,1],[154,0]]),
    track('notePink','y',[[0,49],[85,24],[107,50],[154,26]]),
    track('noteGold','opacity',[[0,0],[53,0],[68,1],[108,0],[122,0],[135,1],[166,0]]),
    track('noteGold','y',[[0,54],[53,54],[108,30],[122,50],[166,29]]),
    ...connectedArm('left',leftShoulder,[[0,77,106],[31,68,98],[55,74,107],[81,67,98],[108,74,107],[132,69,98],[166,77,106]]),
    ...connectedArm('right',rightShoulder,[[0,134,109],[31,130,108],[55,138,97],[81,130,108],[108,138,97],[132,130,108],[166,134,109]])
]);
animation('Work',149,[
    ...propTracks('laptop',149),
    track('laptop','y',[[0,118],[25,112],[135,112],[149,117]]),
    track('head','y',[[0,65],[25,70],[70,66],[111,70],[149,65]]),
    track('eyes','scaleY',[[0,1],[77,1],[82,0.12],[90,1],[149,1]]),
    ...connectedArm('left',leftShoulder,[[0,77,106],[28,83,111],[40,82,107],[50,83,113],[62,86,107],[74,85,112],[89,88,107],[104,85,112],[123,85,107],[149,77,106]]),
    ...connectedArm('right',rightShoulder,[[0,134,109],[28,131,111],[39,131,113],[50,130,107],[62,132,112],[74,130,107],[89,131,112],[104,133,107],[123,132,111],[149,134,109]])
]);
animation('Read',167,[
    ...propTracks('book',167),
    track('book','y',[[0,115],[24,105],[147,105],[167,115]]),
    track('bookPage','opacity',[[0,0],[62,0],[69,1],[105,1],[110,0]]),
    track('bookPage','scaleX',[[0,1],[69,1],[108,-1]]),
    track('bookPage','rotation',[[0,0],[69,0],[89,-11],[108,0]]),
    track('head','rotation',[[0,0],[34,6],[73,-6],[116,5],[167,0]]),
    track('eyes','scaleY',[[0,1],[102,1],[108,0.12],[116,1],[167,1]]),
    ...connectedArm('left',leftShoulder,[[0,77,106],[24,73,111],[149,73,111],[167,77,106]]),
    ...connectedArm('right',rightShoulder,[[0,134,109],[24,136,111],[65,136,111],[76,124,95],[106,112,94],[124,136,111],[149,136,111],[167,134,109]])
]);
function ears(name, left, right) {
    const keys = [left,right].flatMap(([x,y,angle], index) => {
        const node = index === 0 ? 'leftEarPose' : 'rightEarPose';
        return [track(node,'x',[[0,x]]),track(node,'y',[[0,y]]),track(node,'rotation',[[0,angle]])];
    });
    animation(name,1,keys);
}
ears('Drooped Ears',[-41,2,0],[39,3,0]);
ears('Upright Ears',[-34,-20,68],[33,-18,-69]);
const reactions = ['Write','Discard','Recover','Wake','Blink','Tea','Music','Work','Read']
    .map(name=>[name,Math.round(scene.animations.find(clip=>clip.name===name).duration / 60 * 1000)]);
scene.stateMachine = {name:'Sheep',inputs:[...reactions.map(([name])=>({name,type:'trigger'})),{name:'Upright',type:'bool',initial:false}],
    layers:[
        {name:'Activity',states:['Idle',...reactions.map(([name])=>name)].map(name=>({name,animation:name})),
            transitions:[{from:'entry',to:'Idle'},...reactions.flatMap(([name, time])=>[
                {from:'Idle',to:name,condition:{input:name}}, {from:name,to:'Idle',exitTimeMs:time-18}
            ])]},
        {name:'Ear position',states:['Drooped Ears','Upright Ears'].map(name=>({name,animation:name})),transitions:[
            {from:'entry',to:'Drooped Ears'},
            {from:'Drooped Ears',to:'Upright Ears',condition:{input:'Upright',value:true}},
            {from:'Upright Ears',to:'Drooped Ears',condition:{input:'Upright',value:false}},
        ]}
    ]};
const {bytes,warnings}=createRiv(scene);
if(warnings.length) throw new Error(warnings.join('\n'));
writeFileSync(output,bytes);
