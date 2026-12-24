// The pen that motifs.js draws with, in a browser. Pen.swift and Pen.cs do the same.
class Tone{constructor(h){if(typeof h==="string"){const v=parseInt(h,16);this.r=(v>>16&255)/255;this.g=(v>>8&255)/255;this.b=(v&255)/255}else[this.r,this.g,this.b]=h}
 to(o,t){return new Tone([this.r+(o.r-this.r)*t,this.g+(o.g-this.g)*t,this.b+(o.b-this.b)*t])}
 at(a){return `rgba(${Math.round(this.r*255)},${Math.round(this.g*255)},${Math.round(this.b*255)},${Math.min(1,Math.max(0,a))})`}}
const {sin,cos,sqrt,pow,abs,exp,min,max,floor}=Math;const mod=(a,b)=>a-b*Math.floor(a/b);
const MORE=[["Abyss",1,"04100F","0C3A3C","3FB8AF","020807","C9FFF2"],["Rose Gold",1,"150C0D","53282F","E39A8C","0B0506","FFE1D2"],["Neon",1,"0B0620","3A1470","FF4FA3","060312","5DE8FF"],["Gold",1,"100C05","453414","E9B44C","080602","FFEFC2"],["Crimson",1,"12050A","5A0F26","F0325A","090206","FFC2B8"],
["Mint",0,"CDEBDD","93D2B7","F5FFF9","2F6B55","2FA57C"],["Peach",0,"FBDCCB","F6B596","FFF6EC","96503A","F0705A"],["Lilac",0,"DCD3F0","B7A5E0","FAF6FF","56427F","8E6AD8"],["Sunlight",0,"F8E8BC","F0CE76","FFFDF0","8A6420","E89A1E"]];
function paint(canvas,W,H,name,pal,index,p,seed){const g=canvas.getContext("2d");const[n,dk,a,b,c,d,e]=pal;const dark=!!dk;
 const top=new Tone(a),mid=new Tone(b),glow=new Tone(c),near=new Tone(d),acc=new Tone(e),white=new Tone("FFFFFF"),black=new Tone("000000"),sun=dark?acc.to(white,0.55):glow.to(white,0.75),u=H/100;
 let s=(seed*7919+p*131+index*17+1)>>>0;const r=()=>{s=(s+0x6D2B79F5)>>>0;let t=s;t=Math.imul(t^(t>>>15),t|1)>>>0;t=(t^(t+Math.imul(t^(t>>>7),t|61)))>>>0;return((t^(t>>>14))>>>0)/4294967296};
 const each=(k,f)=>{for(let i=0;i<k;i++)f(i)};const hash=(x,y)=>{const v=sin(x*12.9898+y*78.233+seed*3.7)*43758.5453;return v-Math.floor(v)};
 const lin=(x0,y0,x1,y1,l)=>{const q=g.createLinearGradient(x0,y0,x1,y1);for(const[o,k]of l)q.addColorStop(o,k);return q};const rad=(x,y,R,l)=>{const q=g.createRadialGradient(x,y,0,x,y,R);for(const[o,k]of l)q.addColorStop(o,k);return q};
 const all=f=>{g.fillStyle=f;g.fillRect(0,0,W,H)};
 const cover2=(x0,y0,x1,y1,c0,c1)=>all(lin(x0,y0,x1,y1,[[0,c0],[1,c1]])),cover3=(x0,y0,x1,y1,c0,o,c1,c2)=>all(lin(x0,y0,x1,y1,[[0,c0],[o,c1],[1,c2]]));
 const shine=(x,y,R,c0,o,c1,c2)=>{g.fillStyle=rad(x,y,R,[[0,c0],[o,c1],[1,c2]]);g.beginPath();g.arc(x,y,R,0,6.2832);g.fill()};
 const sky=h=>{const l=mid.to(glow,0.8).at(1);all(lin(0,0,0,H,[[0,top.at(1)],[h*0.62,mid.at(1)],[h,l],[1,l]]))};
 const dot=(x,y,R,k)=>{g.fillStyle=k;g.beginPath();g.arc(x,y,Math.max(0,R),0,6.2832);g.fill()},ring=(x,y,R,w,k)=>{g.strokeStyle=k;g.lineWidth=w;g.beginPath();g.arc(x,y,R,0,6.2832);g.stroke()},oval=(x,y,rx,ry,t,k)=>{g.fillStyle=k;g.beginPath();g.ellipse(x,y,rx,ry,t,0,6.2832);g.fill()};
 const stars=(k,low,a)=>{const c=dark?white:acc;each(k,()=>{const x=r()*W,y=pow(r(),1.4)*low,z=(0.05+r()*r()*0.22)*u;dot(x,y,z,c.at(a*(0.25+r()*0.75)))})};
 const waves=(k,rough)=>{const w=[];each(k,i=>w.push([0.6+pow(1.85,i)*(0.8+r()*0.5),r()*6.283185,pow(rough,i)]));const t=w.reduce((a,b)=>a+b[2],0);return x=>w.reduce((a,[f,h,m])=>a+sin(x*f*6.283185+h)*m,0)/t};const sharp=(f,m)=>x=>-abs(f(x))*m+0.4;
 let pts=[];const start=()=>{g.beginPath();pts=[]},go=(x,y)=>{g.moveTo(x,y);pts.push([x,y])},on=(x,y)=>{pts.length?g.lineTo(x,y):g.moveTo(x,y);pts.push([x,y])},shut=()=>g.closePath(),curve=(a,b,x,y)=>g.quadraticCurveTo(a,b,x,y),circle=(x,y,R)=>g.arc(x,y,R,0,6.283186),arc=(x,y,R,a,b)=>each(33,i=>on(x+cos(a+(b-a)*i/32)*R,y+sin(a+(b-a)*i/32)*R));
 const fill=k=>{g.fillStyle=k;g.fill()},fillBlend=(x0,y0,x1,y1,a,b)=>fill(lin(x0,y0,x1,y1,[[0,a],[1,b]])),fillShine=(x,y,R,a,o,b,c)=>fill(rad(x,y,R,[[0,a],[o,b],[1,c]])),line=(w,k)=>{g.lineWidth=w;g.lineCap=g.lineJoin="round";g.strokeStyle=k;g.stroke()};
 const fillDown=(y,k)=>{g.save();g.beginPath();pts.forEach(([a,b],i)=>i?g.lineTo(a,b):g.moveTo(a,b));g.lineTo(W,y);g.lineTo(0,y);g.closePath();g.fillStyle=k;g.fill();g.restore();g.beginPath();pts.forEach(([a,b],i)=>i?g.lineTo(a,b):g.moveTo(a,b))};
 const hill=(y,z,f)=>{start();go(0,H);each(361,i=>on(W*i/360,y+f(i/360)*z));on(W,H);shut()},crest=(y,z,f)=>{start();each(361,i=>on(W*i/360,y+f(i/360)*z))};
 const box=(x,y,w,h,R,k)=>{g.fillStyle=k;if(R>0){g.beginPath();g.roundRect(x,y,w,h,R);g.fill()}else g.fillRect(x,y,w,h)},outline=(x,y,w,h,R,l,k)=>{g.strokeStyle=k;g.lineWidth=l;g.beginPath();g.roundRect(x,y,w,h,R);g.stroke()};
 const push=(x,y,t)=>{g.save();g.translate(x,y);g.rotate(t)},pop=()=>g.restore(),clip=()=>g.clip(),add=y=>g.globalCompositeOperation=y?"lighter":"source-over";
 /*MOTIFS*/
}
