// Every wallpaper is drawn from a few numbers. Written so that it ports line by line to CoreGraphics.
const PAL=[
["Ember",1,"120908","4A1812","E5402B","0A0504","F0A06A"],["Copper",1,"15100D","4E2C1C","D98A5B","0C0705","F6D3B0"],
["Red Planet",1,"1C0906","6E2614","E98B52","140503","FFD9A8"],["Polar",1,"04070F","0F2747","4F9AD6","02040A","BFE6FF"],
["Violet",1,"0E081E","3C2068","D67BB4","080412","FBD0E6"],["Lime",1,"060D08","153421","86BF62","030704","E4F7B8"],
["Midnight",1,"050713","131B40","5B6FCB","03040B","D3DAFF"],["Graphite",1,"0A0A0B","26272B","8D9096","050506","F2F2F2"],
["Dawn",0,"F1CDB4","F4AE84","FFF0D6","8E4630","E5402B"],["Sand",0,"EBD9C1","DDB78B","FFF4E0","85593A","D98A5B"],
["Frost",0,"C9DEEC","A3C6DD","FFFFFF","476E8C","5FA9DB"],["Blossom",0,"F1D3DE","E5A9C1","FFF1F5","824660","D67BB4"],
["Meadow",0,"DDEACA","B1CD8E","FCFFF0","4B6A35","86BF62"],["Lagoon",0,"C5E6E6","7FC4C6","F8FFFF","28646A","3FA8AC"],
["Haze",0,"DEDEE3","B9BBC4","FFFFFF","5F626C","8D9096"]];
const SETS=["Ridges","Dunes","Ocean","Aurora","Moonrise","Orbit","Launch","Dot Matrix","Silk","Glass"];
function rng(seed){let s=seed>>>0;return()=>{s=(s+0x6D2B79F5)>>>0;let t=s;t=Math.imul(t^(t>>>15),t|1)>>>0;t=(t^(t+Math.imul(t^(t>>>7),t|61)))>>>0;return((t^(t>>>14))>>>0)/4294967296}}
const hx=h=>[0,2,4].map(i=>parseInt(h.substr(i,2),16));
const mix=(a,b,t)=>{const x=hx(a),y=hx(b);return x.map((v,i)=>Math.round(v+(y[i]-v)*t).toString(16).padStart(2,"0")).join("")};
const col=(h,a=1)=>`rgba(${hx(h).join(",")},${a})`;
function draw(c,W,H,set,p,seed){const g=c.getContext("2d");const[n,dark,top,mid,glow,near,acc]=PAL[p];const r=rng(seed*7919+p*131+SETS.indexOf(set)*17+1);const u=H/100;
 const lin=(x0,y0,x1,y1,st)=>{const q=g.createLinearGradient(x0,y0,x1,y1);for(const[o,k]of st)q.addColorStop(o,k);return q};
 const rad=(x,y,R,st)=>{const q=g.createRadialGradient(x,y,0,x,y,R);for(const[o,k]of st)q.addColorStop(o,k);return q};
 const all=f=>{g.fillStyle=f;g.fillRect(0,0,W,H)};
 const waves=(k,rough)=>{const w=[];for(let i=0;i<k;i++)w.push([0.6+Math.pow(1.85,i)*(0.8+r()*0.5),r()*6.283,Math.pow(rough,i)]);const s=w.reduce((a,b)=>a+b[2],0);return x=>w.reduce((a,[f,ph,m])=>a+Math.sin(x*f*6.283+ph)*m,0)/s};
 const land=(y,amp,f,fill)=>{g.beginPath();g.moveTo(0,H);const N=240;for(let i=0;i<=N;i++){g.lineTo(W*i/N,y+f(i/N)*amp)}g.lineTo(W,H);g.closePath();g.fillStyle=fill;g.fill()};
 const stars=(k,yMax,a)=>{for(let i=0;i<k;i++){const x=r()*W,y=Math.pow(r(),1.4)*yMax,d=(0.05+r()*r()*0.22)*u;g.fillStyle=col(dark?"FFFFFF":acc,a*(0.25+r()*0.75));g.beginPath();g.arc(x,y,d,0,6.283);g.fill()}};
 const sky=(h)=>all(lin(0,0,0,H,[[0,col(top)],[h*0.62,col(mid)],[h,col(mix(mid,glow,0.8))],[1,col(mix(mid,glow,0.8))]]));
 if(set==="Ridges"){sky(0.66);if(dark)stars(150,H*0.5,0.8);const sx=W*(0.25+r()*0.5),sy=H*(0.46+r()*0.1);all(rad(sx,sy,H*0.7,[[0,col(glow,0.75)],[0.25,col(glow,0.32)],[1,col(glow,0)]]));
  g.fillStyle=col(mix(acc,"FFFFFF",0.55),0.95);g.beginPath();g.arc(sx,sy,H*0.032,0,6.283);g.fill();
  for(let i=0;i<7;i++){const t=i/6,f=waves(7,0.62),y=H*(0.55+0.4*t);land(y,H*(0.10-0.03*t),x=>-Math.abs(f(x))*1.5+0.4,lin(0,y-H*0.12,0,y+H*0.25,[[0,col(mix(mix(mid,glow,0.62),near,Math.pow(t,0.8)))],[1,col(mix(mix(mid,glow,0.8),near,Math.pow(t,0.9)*0.94))]]))}}
 if(set==="Dunes"){sky(0.55);all(rad(W*(0.2+r()*0.6),H*0.4,H*0.8,[[0,col(glow,0.6)],[1,col(glow,0)]]));if(dark)stars(110,H*0.4,0.7);
  for(let i=0;i<6;i++){const t=i/5,f=waves(2,0.35),y=H*(0.48+0.46*t);land(y,H*(0.07+0.05*t),f,lin(0,y-H*0.1,W*0.25,y+H*0.32,[[0,col(mix(mix(glow,acc,0.35),near,t*0.55))],[0.32,col(mix(mid,near,0.25+t*0.45))],[1,col(mix(mid,near,0.5+t*0.5))]]));
   g.save();g.lineWidth=u*0.18;g.strokeStyle=col(mix(acc,"FFFFFF",0.3),0.5-0.05*i);g.beginPath();for(let k=0;k<=240;k++){const x=k/240;g[k?"lineTo":"moveTo"](W*x,y+f(x)*H*(0.07+0.05*t))}g.stroke();g.restore()}}
 if(set==="Ocean"){const hz=H*(0.42+r()*0.1);sky(hz/H);if(dark)stars(130,hz*0.8,0.8);const sx=W*(0.3+r()*0.4);all(rad(sx,hz,H*0.62,[[0,col(glow,0.85)],[0.3,col(glow,0.3)],[1,col(glow,0)]]));
  g.save();g.beginPath();g.rect(0,0,W,hz);g.clip();g.fillStyle=col(mix(acc,"FFFFFF",0.6));g.beginPath();g.arc(sx,hz-H*0.012,H*0.06,0,6.283);g.fill();g.restore();
  g.fillStyle=lin(0,hz,0,H,[[0,col(mix(mid,glow,0.45))],[0.3,col(mix(mid,near,0.35))],[1,col(near)]]);g.fillRect(0,hz,W,H-hz);
  for(let i=0;i<900;i++){const t=Math.pow(r(),1.6),y=hz+t*(H-hz),s=0.02+t*0.16,away=(r()+r()+r()-1.5)*W*(0.03+t*0.22);const lit=Math.exp(-Math.pow(away/(W*(0.03+t*0.12)),2));const x=(r()<0.55?sx+away:r()*W);const a=r()<0.55?0.10+0.5*lit*r():0.05*r();g.fillStyle=col(mix(acc,"FFFFFF",0.45),a);g.beginPath();g.ellipse(x,y,W*s*0.16*(0.4+r()),u*(0.03+t*0.16),0,0,6.283);g.fill()}}
 if(set==="Aurora"){const lo=dark?near:mid;all(lin(0,0,0,H,[[0,col(top)],[0.75,col(mix(top,mid,0.8))],[1,col(mix(mid,glow,0.3))]]));if(dark)stars(220,H*0.8,0.85);
  for(let b=0;b<3;b++){const f=waves(4,0.5),hue=[glow,mix(glow,acc,0.6),mix(glow,mid,0.3)][b],base=H*(0.40+b*0.13);const N=260;g.globalCompositeOperation=dark?"lighter":"source-over";for(let i=0;i<N;i++){const x=i/N,y=base+f(x)*H*0.14,h=H*(0.30+0.16*Math.sin(x*21+b*2)+0.08*Math.sin(x*57+b)),a=(dark?0.42:0.3)*(0.45+0.55*Math.abs(Math.sin(x*33+b*1.7+f(x)*3)));g.fillStyle=lin(0,y-h,0,y+H*0.03,[[0,col(hue,0)],[0.75,col(hue,a*0.5)],[0.95,col(mix(hue,"FFFFFF",0.25),a)],[1,col(hue,0)]]);g.fillRect(W*x,y-h,W/N+1,h+H*0.03)}g.globalCompositeOperation="source-over"}
  for(let i=0;i<3;i++){const f=waves(8,0.62);land(H*(0.80+i*0.07),H*0.07,x=>-Math.abs(f(x))*1.6+0.4,col(mix(mix(lo,mid,0.35),near,0.3+i*0.35)))}}
 if(set==="Moonrise"){sky(0.8);if(dark)stars(260,H*0.75,0.9);const x=W*(0.3+r()*0.4),y=H*(0.30+r()*0.14),R=H*(0.11+r()*0.05);all(rad(x,y,R*4.6,[[0,col(acc,0.5)],[0.25,col(acc,0.22)],[1,col(acc,0)]]));
  g.save();g.beginPath();g.arc(x,y,R,0,6.283);g.clip();g.fillStyle=rad(x-R*0.35,y-R*0.4,R*1.9,[[0,col(mix(acc,"FFFFFF",0.8))],[0.6,col(mix(acc,"FFFFFF",0.35))],[1,col(mix(acc,mid,0.5))]]);g.fillRect(x-R,y-R,2*R,2*R);for(let i=0;i<22;i++){const a=r()*6.283,q=Math.sqrt(r())*R*0.9,d=R*(0.04+r()*r()*0.24);g.fillStyle=col(mix(acc,mid,0.55),0.16);g.beginPath();g.arc(x+Math.cos(a)*q,y+Math.sin(a)*q,d,0,6.283);g.fill()}g.restore();
  for(let i=0;i<5;i++){const t=i/4,f=waves(6,0.55),yy=H*(0.70+0.24*t);land(yy,H*0.07,x=>-Math.abs(f(x))*1.3+0.4,lin(0,yy-H*0.08,0,yy+H*0.2,[[0,col(mix(mix(mid,glow,0.3),near,t))],[1,col(mix(mix(mid,glow,0.5),near,t*0.9))]]))}}
 if(set==="Orbit"){all(lin(0,0,W*0.4,H,[[0,col(dark?mix(near,top,0.5):top)],[1,col(dark?near:mid)]]));stars(dark?420:60,H,0.9);const R=H*(1.5+r()*0.7),x=W*(0.25+r()*0.5),y=H*(0.60+r()*0.12)+R;
  all((()=>{const q=g.createRadialGradient(x,y,R*0.985,x,y,R*1.16);q.addColorStop(0,col(mix(glow,"FFFFFF",0.35),0.95));q.addColorStop(0.12,col(glow,0.6));q.addColorStop(0.45,col(glow,0.16));q.addColorStop(1,col(glow,0));return q})());
  g.save();g.beginPath();g.arc(x,y,R,0,6.283);g.clip();g.fillStyle=(()=>{const q=g.createRadialGradient(x+R*0.1,y-R*0.12,R*0.5,x,y,R);q.addColorStop(0,col(near));q.addColorStop(0.72,col(mix(near,mid,0.45)));q.addColorStop(0.95,col(mix(mid,glow,0.45)));q.addColorStop(1,col(mix(glow,"FFFFFF",0.25)));return q})();g.fillRect(0,0,W,H);
  for(let i=0;i<60;i++){const a=-1.5708+(r()-0.5)*1.4,q=R*(0.72+r()*0.26);g.strokeStyle=col(mix(acc,"FFFFFF",0.3),0.04+r()*0.10);g.lineWidth=u*(0.3+r()*1.6);g.lineCap="round";g.beginPath();g.arc(x,y,q,a,a+0.02+r()*0.12);g.stroke()}g.restore();
  const ox=W*(0.15+r()*0.7),oy=H*(0.18+r()*0.2);g.fillStyle=col(mix(acc,"FFFFFF",0.5));g.beginPath();g.arc(ox,oy,u*0.9,0,6.283);g.fill()}
 if(set==="Launch"){sky(0.86);if(dark)stars(240,H*0.8,0.85);const x0=W*(0.2+r()*0.2),y0=H*0.88,x1=W*(0.72+r()*0.2),y1=H*0.1,cx=x0+W*0.02,cy=H*0.12;const at=t=>[(1-t)*(1-t)*x0+2*(1-t)*t*cx+t*t*x1,(1-t)*(1-t)*y0+2*(1-t)*t*cy+t*t*y1];
  all(rad(x0,y0,H*0.55,[[0,col(glow,0.85)],[0.3,col(glow,0.3)],[1,col(glow,0)]]));g.lineCap="round";const M=220;for(const[w,a,k]of[[7,0.035,glow],[3.2,0.08,glow],[1.3,0.3,mix(acc,glow,0.4)],[0.5,1,mix(acc,"FFFFFF",0.6)]])for(let i=0;i<M;i++){const t=i/M,p1=at(t),p2=at((i+1)/M);g.strokeStyle=col(k,Math.min(1,a*(1.15-t*0.85)));g.lineWidth=u*w*(1-t*0.72);g.beginPath();g.moveTo(...p1);g.lineTo(...p2);g.stroke()}
  for(let i=0;i<26;i++){const d=(r()-0.5),q=H*(0.02+r()*0.055);g.fillStyle=rad(x0+d*W*0.17,y0-r()*H*0.03,q*1.6,[[0,col(mix(acc,"FFFFFF",0.35),0.30)],[1,col(glow,0)]]);g.fillRect(0,0,W,H)}
  const f=waves(5,0.5);land(H*0.90,H*0.015,f,col(near));g.fillStyle=col(near);g.fillRect(x0-W*0.018,H*0.78,u*0.7,H*0.12);g.fillRect(x0-W*0.018-u*0.6,H*0.80,u*1.9,u*0.4)}
 if(set==="Dot Matrix"){all(lin(0,0,W,H,[[0,col(top)],[1,col(dark?near:mid)]]));const f=waves(3,0.6),q=waves(3,0.6),gap=H/46;for(let y=gap/2;y<H;y+=gap)for(let x=gap/2;x<W;x+=gap){const X=x/W,Y=y/H;let v=0.5+0.5*Math.sin((Y*2.2+f(X)*0.9+q(Y*0.6+X*0.3)*0.7)*3.1416*1.7);v=Math.pow(v,2.6);const d=gap*(0.10+0.34*v);g.fillStyle=col(mix(mix(mid,glow,dark?0.18:0.35),mix(glow,acc,v*0.7),v),0.35+0.65*v);g.beginPath();g.arc(x,y,d,0,6.283);g.fill()}}
 if(set==="Silk"){all(lin(0,0,W,H,[[0,col(top)],[0.6,col(mid)],[1,col(dark?near:mix(mid,glow,0.5))]]));for(let b=0;b<3;b++){const a=waves(3,0.45),z=waves(3,0.45),y=H*(0.25+b*0.25),M=150,tone=[glow,acc,mix(glow,mid,0.4)][b];for(let i=0;i<M;i++){const t=i/M;g.strokeStyle=col(mix(tone,"FFFFFF",0.25*Math.sin(t*3.14)),(dark?0.22:0.3)*Math.pow(Math.sin(t*3.1416),1.5));g.lineWidth=u*0.13;g.beginPath();for(let k=0;k<=90;k++){const x=k/90;g[k?"lineTo":"moveTo"](W*x,y+a(x)*H*0.22+(z(x*0.8+0.1)*H*0.26+H*0.04)*(t-0.5)*2)}g.stroke()}}}
 if(set==="Glass"){all(lin(0,0,W,H,[[0,col(mix(top,glow,0.35))],[0.5,col(mid)],[1,col(near)]]));all(rad(W*(0.2+r()*0.6),H*(0.2+r()*0.4),H*0.7,[[0,col(glow,0.85)],[1,col(glow,0)]]));all(rad(W*r(),H*(0.7+r()*0.3),H*0.6,[[0,col(acc,0.45)],[1,col(acc,0)]]));
  for(let i=0;i<9;i++){const w=H*(0.34+r()*0.5),x=W*(0.06+r()*0.88),y=H*(0.08+r()*0.84),a=(r()-0.5)*1.1;g.save();g.translate(x,y);g.rotate(a);const h=w*(0.32+r()*0.5),R=h*0.32;g.beginPath();g.roundRect(-w/2,-h/2,w,h,R);g.fillStyle=lin(-w/2,-h/2,w/2,h/2,[[0,col("FFFFFF",dark?0.20:0.42)],[0.45,col(glow,0.10)],[1,col(near,dark?0.28:0.12)]]);g.fill();g.lineWidth=u*0.16;g.strokeStyle=lin(-w/2,-h/2,w/2,h/2,[[0,col("FFFFFF",0.75)],[0.5,col("FFFFFF",0.06)],[1,col("FFFFFF",0.4)]]);g.stroke();g.restore()}}
}
