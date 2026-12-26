"""Draws Kestrel OS's original app icons (SVG) and renders them to PNG with Chrome."""
import math, sys, os, io
from PIL import Image
from playwright.sync_api import sync_playwright

defs=[]
def lg(id,*stops,x1=0,y1=0,x2=0,y2=1):
    n=len(stops)-1
    s=''.join(f'<stop offset="{i/n}" stop-color="{c}"/>' for i,c in enumerate(stops))
    return f'<linearGradient id="{id}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{s}</linearGradient>'
COMMON='''<filter id="ds" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="20" stdDeviation="22" flood-color="#000" flood-opacity=".30"/></filter>
<filter id="ss" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="9" stdDeviation="9" flood-color="#000" flood-opacity=".26"/></filter>
<radialGradient id="lit" cx=".5" cy="-.05" r=".95"><stop offset="0" stop-color="#fff" stop-opacity=".34"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
'''+lg('white','#ffffff','#e3e9f4')+lg('cream','#fffaf0','#f3dfc0')
def R(x,y,w,h,r,f,x2=''): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}" {x2}/>'
def C(x,y,r,f,x2=''): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" {x2}/>'
def P(d,f,x2=''): return f'<path d="{d}" fill="{f}" {x2}/>'
def L(d,c,w,x2=''): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" {x2}/>'
def G(s,x2='filter="url(#ds)"'): return f'<g {x2}>{s}</g>'
def star(cx,cy,r,k=.16):
    a=r*k
    return f'M{cx} {cy-r}Q{cx+a} {cy-a} {cx+r} {cy}Q{cx+a} {cy+a} {cx} {cy+r}Q{cx-a} {cy+a} {cx-r} {cy}Q{cx-a} {cy-a} {cx} {cy-r}Z'

I={}   # id: (background stops, extra defs, art)

# --- apps: a fanned stack of tiles
I['apps']=(['#33d6e8','#2440d8'],lg('a','#ffd166','#ff9f1c')+lg('b','#ff7a8a','#e63967'),
'<g transform="translate(512 520) scale(1.16) translate(-512 -516)">'+G(R(330,214,364,364,92,'url(#b)','transform="rotate(-12 512 396)"'))+G(R(290,300,444,444,110,'url(#a)','transform="rotate(-4 512 522)"'))+
 G(R(252,392,520,420,116,'url(#white)'))+''.join(C(x,y,46,c) for x,y,c in[(392,520,'#2f6bf0'),(512,520,'#22b8cf'),(632,520,'#ff8a3d'),(392,676,'#e63967'),(512,676,'#7a5af8'),(632,676,'#2fbf71')])+'</g>')

# --- perch: a kestrel sitting on a branch
I['perch']=(['#ffb35c','#7a2fd0'],lg('a','#d9713c','#a8431f')+lg('b','#6f86a6','#43587a')+lg('w','#8a5a3c','#5d3724'),
 G(L('M150 742C340 704 640 716 884 672','url(#w)',54)+L('M690 700C740 640 790 616 836 604','url(#w)',30)+P('M836 604c10-62 58-92 116-90c-2 62-50 100-116 90Z','#7ed957')) +
 G(P('M566 726L676 902L606 930L486 742Z','url(#b)')+P('M630 829L676 902L606 930L560 858Z','#26344d')+
   P('M372 250C486 196 604 262 632 384C662 510 654 640 596 738C520 780 420 756 372 676C322 592 330 520 336 452C302 440 282 420 270 396C292 318 322 274 372 250Z','url(#cream)')+
   P('M470 362C590 372 664 520 634 738C612 762 590 772 566 768C470 690 430 500 470 362Z','url(#a)')+
   ''.join(C(x,y,13,'#5b2412') for x,y in[(520,470),(572,530),(520,570),(584,620),(544,668)])+
   P('M372 250C486 196 604 262 632 384C560 404 520 372 452 372C410 372 380 350 352 356C330 340 318 330 312 322C326 288 344 264 372 250Z','url(#b)')+
   P('M312 322C296 344 280 368 270 396C246 392 226 410 224 446C254 442 288 440 316 442C340 416 346 380 336 340Z','#f7b52c')+P('M224 446C224 418 236 400 256 394C262 412 256 432 224 446Z','#33405a')+
   L('M392 372C396 412 390 442 376 470','#33405a',26)+C(396,338,30,'#1b2335')+C(405,328,9,'#fff'))+
 L('M430 744v36M480 750v34','#f7b52c',22))

# --- settings: a soft cog with an amber hub
cog=''.join(R(462,176,100,672,50,'url(#white)',f'transform="rotate({i*45} 512 512)"') for i in range(4))
I['settings']=(['#5b6b86','#232c3f'],lg('a','#ffc75a','#ff8a2b'),
 G(cog+C(512,512,266,'url(#white)'))+C(512,512,172,'#2c374e')+G(C(512,512,112,'url(#a)'),'filter="url(#ss)"')+C(512,512,42,'#2c374e'))

# --- credits: two overlapping hearts
def heart(cx,cy,s): return f'M{cx} {cy+.95*s}C{cx-1.5*s} {cy+.1*s} {cx-1.15*s} {cy-.95*s} {cx-.52*s} {cy-.9*s}C{cx-.22*s} {cy-.88*s} {cx-.06*s} {cy-.7*s} {cx} {cy-.5*s}C{cx+.06*s} {cy-.7*s} {cx+.22*s} {cy-.88*s} {cx+.52*s} {cy-.9*s}C{cx+1.15*s} {cy-.95*s} {cx+1.5*s} {cy+.1*s} {cx} {cy+.95*s}Z'
I['credits']=(['#ff7f8f','#c01748'],lg('a','#ffd4c2','#ff9d8a'),
 G(P(heart(640,420,220),'url(#a)','transform="rotate(14 640 420)"'))+G(P(heart(460,560,300),'url(#white)','transform="rotate(-8 460 560)"'))+L('M300 512C300 454 330 424 372 420','#ff8fa3',34,'opacity=".75"'))

# --- files: a folder with papers peeking out
I['files']=(['#7cc7ff','#1a56d6'],lg('a','#ffd98a','#ffb02e')+lg('b','#f59a1c','#dd7a0c'),
 G(P('M190 330a62 62 0 0 1 62-62h160c26 0 44 12 58 34l22 34h280a62 62 0 0 1 62 62v330a62 62 0 0 1-62 62H252a62 62 0 0 1-62-62Z','url(#b)'))+
 G(R(286,300,420,360,36,'#ffffff','transform="rotate(-5 496 480)"')+R(330,326,420,360,36,'#dfeaff','transform="rotate(3 540 506)"'),'filter="url(#ss)"')+
 G(P('M206 464h612c42 0 70 36 60 76l-52 210c-8 32-32 50-64 50H254c-34 0-60-22-66-56L146 536c-6-40 20-72 60-72Z','url(#a)'))+R(420,690,184,30,15,'#d98306','opacity=".55"'))

# --- photos: tilted prints with a landscape
I['photos']=(['#ffc36b','#e8417f'],lg('a','#8fd8ff','#e7f7ff')+'<clipPath id="k"><rect x="300" y="346" width="424" height="324" rx="26"/></clipPath>',
 G(R(286,250,480,500,54,'#ffe3ee','transform="rotate(13 526 500)"'))+
 G(R(256,302,512,520,58,'url(#white)')+f'<g clip-path="url(#k)">{R(300,346,424,324,0,"url(#a)")}{C(614,440,48,"#ffc531")}{P("M270 690L446 456L640 690Z","#2f9e78")}{P("M470 690L610 530L770 690Z","#1f7a63")}{P("M446 456L396 522L436 546L468 520L500 522Z","#fff")}</g>','filter="url(#ds)" transform="rotate(-5 512 562)"'))

# --- camera
I['camera']=(['#8fa3c0','#28324a'],lg('a','#ff9a62','#e5522d')+lg('l','#5a6fe0','#1a1f4a')+lg('b','#ffffff','#d5dcea'),
 G(R(396,236,232,150,48,'#e9edf6')+R(168,316,688,472,104,'url(#b)')+P('M168 470h688v66H168Z','url(#a)')+R(236,280,104,60,24,'#ff8752'))+
 G(C(512,556,196,'#2a3247'))+C(512,556,160,'url(#white)')+C(512,556,134,'url(#l)')+C(512,556,72,'#0f1230')+C(466,506,34,'#fff','opacity=".85"')+C(560,610,16,'#9fb4ff','opacity=".8"')+C(772,404,26,'#ffc531'))

# --- music: a record with a note
I['music']=(['#ff7a6b','#a3145f'],lg('a','#ffd166','#ff9f1c'),
 G(C(476,540,304,'#1d1530'))+''.join(f'<circle cx="476" cy="540" r="{r}" fill="none" stroke="#fff" stroke-opacity=".13" stroke-width="7"/>' for r in(262,224,186))+
 P('M476 540L290 318A290 290 0 0 1 420 256Z','#fff','opacity=".13"')+P('M476 540L662 762A290 290 0 0 1 532 824Z','#fff','opacity=".10"')+C(476,540,116,'url(#a)')+C(476,540,24,'#1d1530')+
 G(L('M664 590V262','#fff',46)+P('M641 262c0-24 18-36 38-28c86 34 150 72 158 176c2 24-24 28-34 10c-24-44-66-66-116-74Z','#fff')+f'<ellipse cx="606" cy="606" rx="92" ry="70" fill="url(#white)" transform="rotate(-18 606 606)"/>'))

# --- browser "Glide": a paper glider over a horizon
I['browser']=(['#56d3ff','#1650d8'],lg('a','#ffffff','#dcecff')+lg('b','#bcd6ff','#86aef5'),
 L('M170 772C320 690 380 640 420 560','#fff',22,'stroke-dasharray="2 52" opacity=".85"')+
 G(P('M860 196L470 640L560 800C572 822 600 820 610 796Z','url(#b)')+P('M860 196L156 452C132 462 132 492 156 502L400 596Z','url(#a)')+P('M860 196L400 596L434 780C438 802 462 806 476 790L548 690Z','#5f8ce8')+P('M860 196L470 640L600 720C612 726 624 720 628 708Z','url(#white)')))

# --- notes: pad and pencil
I['notes']=(['#ffe27a','#f59b14'],lg('a','#ff8f5a','#e8542f'),
 G(R(222,206,520,620,72,'url(#white)')+P('M222 278a72 72 0 0 1 72-72h376a72 72 0 0 1 72 72v62H222Z','#5a4632'))+''.join(C(x,272,17,'#ffe27a') for x in(312,412,512,612,662+0) if x!=662)+
 ''.join(R(292,y,w,30,15,'#cfc6b8') for y,w in((430,372),(514,372),(598,250),(682,170)))+
 G(f'<g transform="rotate(38 660 640)">{R(612,330,96,390,0,"url(#a)")}{R(644,330,32,390,0,"#ffb287")}{R(612,262,96,78,30,"#f47fa2")}{R(612,322,96,34,0,"#d8dfea")}{P("M612 720L660 834L708 720Z","#ffe3bd")}{P("M643 794L660 834L677 794Z","#3a2d22")}</g>'))

# --- reminders: a card with ticks
def tick(x,y,s,c,w): return L(f'M{x-s} {y}l{s*.75} {s*.75}l{s*1.3} {-s*1.5}',c,w)
rows=''
for i,(y,c) in enumerate(((374,'#2fbf71'),(530,'#ff8a3d'),(686,'#c5cede'))):
    rows+= (C(322,y,56,c)+tick(320,y+2,25,'#fff',20) if i<2 else f'<circle cx="322" cy="{y}" r="46" fill="none" stroke="{c}" stroke-width="20"/>')+R(420,y-19,[330,250,300][i],38,19,'#b9c5da' if i<2 else '#5b6b8c')
I['reminders']=(['#7cb8ff','#4a3fe0'],'',G(R(190,232,650,600,96,'url(#white)'))+rows)

# --- calendar: page with rings
dots=''.join(R(286+c*120,480+r*112,76,76,24,'#ff5a4f' if (r,c)==(1,2) else '#d3dbe9') for r in range(3) for c in range(4) if not(r==2 and c==3))
I['calendar']=(['#ff8d6b','#c91f3d'],lg('a','#3d4a68','#29334d'),
 G(R(222,232,580,604,88,'url(#white)')+P('M222 320a88 88 0 0 1 88-88h404a88 88 0 0 1 88 88v90H222Z','url(#a)'))+G(''.join(R(x,176,46,130,23,'#ffd166') for x in(358,620)),'filter="url(#ss)"')+dots)

# --- clock
I['clock']=(['#3f5bb5','#101735'],lg('a','#ff9d52','#f0532d'),
 G(C(512,512,318,'url(#cream)'))+''.join(R(500,232,24,h,12,'#28345c',f'transform="rotate({i*30} 512 512)"') for i in range(12) for h in[62 if i%3==0 else 30])+
 G(L('M512 512L406 400','#28345c',46)+L('M512 512L670 372','#28345c',30)+L('M470 588L590 372','url(#a)',0)+L('M512 560V700','#f0532d',16)+C(512,512,40,'url(#a)'),'filter="url(#ss)"'))

# --- weather
I['weather']=(['#5fc3ff','#2458cf'],lg('a','#ffe27a','#ffab1a')+lg('d','#8fe0ff','#4aa9f5'),
 G(''.join(R(614,150,40,84,20,'#ffd25a',f'transform="rotate({i*45} 634 392)"') for i in range(8))+C(634,392,150,'url(#a)'))+
 G(P('M330 716a134 134 0 0 1-14-267a176 176 0 0 1 336-34a152 152 0 0 1 36 301Z','url(#white)','transform="translate(-10 0)"'))+
 G(''.join(P(f'M{x} {y}c26 36 38 54 38 74a38 38 0 0 1-76 0c0-20 12-38 38-74Z','url(#d)') for x,y in((372,752),(512,782),(652,752))),'filter="url(#ss)"'))

# --- calculator
keys=[('#ff8a3d','+'),('#eef2f9','-'),('#eef2f9','x'),('#2fbf71','=')]
ks=''
for i,(c,o) in enumerate(keys):
    x=300+(i%2)*218;y=452+(i//2)*188;cx,cy=x+103,y+78;k='#fff' if i in(0,3) else '#34405c'
    ks+=R(x,y,206,164,46,c)
    ks+={'+':L(f'M{cx-38} {cy}h76M{cx} {cy-38}v76',k,24),'-':L(f'M{cx-38} {cy}h76',k,24),'x':L(f'M{cx-28} {cy-28}l56 56M{cx+28} {cy-28}l-56 56',k,24),'=':L(f'M{cx-38} {cy-20}h76M{cx-38} {cy+22}h76',k,24)}[o]
I['calculator']=(['#ffb14a','#d9481c'],lg('a','#4a5878','#2a344d'),G(R(248,174,528,676,104,'url(#a)'))+R(300,232,424,168,46,'#b9f0d3')+R(590,284,86,64,16,'#2a6b52')+R(478,284,86,64,16,'#2a6b52','opacity=".55"')+ks)

# --- maps: folded map with a pin
I['maps']=(['#7be0a0','#0f7f8f'],lg('a','#ff7a6b','#d92b4b')+'<clipPath id="k"><path d="M170 344L392 270L632 344L854 270V716L632 790L392 716L170 790Z"/></clipPath>',
 G(f'<g clip-path="url(#k)">{R(170,250,684,560,0,"#f4f8ec")}{P("M170 560C330 500 420 640 560 600S760 500 860 560V810H170Z","#8fd6ff")}{L("M150 470C320 400 380 520 520 450S760 380 880 420","#ffc84a",40)}{P("M392 250h240v560H392Z","#0b3b46","opacity=\'.10\'")}{P("M632 250h1v560h-1Z","#0b3b46")}</g>')+
 G(P('M596 690C520 566 444 494 444 382a152 152 0 0 1 304 0C748 494 672 566 596 690Z','url(#a)')+C(596,382,62,'#fff')))

# --- translate: two bubbles
def bub(x,y,w,h,f,tail): return R(x,y,w,h,100,f)+P(tail,f)
I['translate']=(['#58b4ff','#2b2f9e'],lg('a','#ffc75a','#ff8a2b'),
 G(bub(400,396,440,370,'url(#a)','M700 740L776 862L590 760Z')+L('M620 462v26M510 512h220M684 520C660 610 600 660 516 694M556 520C584 606 640 660 726 694','#4b2a08',30))+
 G(bub(180,200,430,370,'url(#white)','M300 540L238 672L430 560Z')+L('M312 478L395 284L478 478M342 414h106','#2b45b8',42)))

# --- assistant: sparks
I['assistant']=(['#5b7bff','#d64fc0'],lg('a','#ffffff','#ffe9c9')+lg('b','#ffe27a','#ffab1a'),
 C(462,546,300,'#fff','opacity=".10"')+G(P(star(462,546,316),'url(#a)'))+G(P(star(748,300,146),'url(#b)'))+G(P(star(744,740,84),'#ffffff'),'filter="url(#ss)"'))

# --- studio: palette and brush
I['studio']=(['#ff9b62','#6a35d9'],lg('a','#ffe27a','#ffab1a')+lg('w','#8a5a3c','#5d3724'),
 G(P('M478 226C286 226 158 360 158 530S290 826 470 826C560 826 566 760 540 706C512 648 548 596 616 596H690C774 596 818 540 806 462C784 320 654 226 478 226Z','url(#cream)'))+
 ''.join(C(x,y,r,c) for x,y,r,c in((304,470,54,'#ff5a4f'),(414,350,54,'#ffb020'),(566,346,54,'#2fbf71'),(300,626,54,'#2f7bf5'),(690,446,46,'#7a5af8')))+
 G(f'<g transform="rotate(40 660 610)">{R(632,300,56,330,28,"url(#w)")}{R(624,590,72,86,10,"#d8dfea")}{P("M624 676h72c22 74-6 124-36 176c-30-52-58-102-36-176Z","#ff5a4f")}</g>'))

# --- journal: book with ribbon
I['journal']=(['#c08bff','#e0508f'],lg('a','#5a3fb8','#36227d')+lg('r','#ffc75a','#ff8a2b'),
 G(R(262,196,520,636,64,'#e9ddff')+R(282,212,500,604,40,'#ffffff')+P('M238 250a64 64 0 0 1 64-64h396a60 60 0 0 1 60 60v510a60 60 0 0 1-60 60H302a64 64 0 0 1-64-64Z','url(#a)'))+
 R(238,186,84,630,40,'#2a1a66')+R(396,300,276,150,34,'#efe6ff')+R(436,346,196,20,10,'#8d74d6')+R(436,386,130,20,10,'#b7a4ea')+G(P('M588 640h92v232l-46-42l-46 42Z','url(#r)'),'filter="url(#ss)"'))

# --- memos: microphone
I['memos']=(['#ff6f61','#6b1033'],lg('a','#ffffff','#dfe5f2'),
 ''.join(R(x,512-h/2-20,34,h,17,'#ffffff','opacity=".5"') for x,h in((176,120),(242,230),(748,230),(814,120)))+
 G(L('M352 470v40a160 160 0 0 0 320 0v-40','#ffd166',42)+L('M512 690v110M412 812h200','#ffd166',42)+R(404,184,216,408,108,'url(#a)'))+''.join(R(448,y,136,24,12,'#c9d1e2') for y in(300,356,412))+C(512,500,26,'#f0433a'))

# --- preview: page and magnifier
I['preview']=(['#9adcff','#3a6fc4'],lg('a','#ff9a62','#e5522d')+lg('g','#e8f8ff','#a9dcff'),
 G(P('M230 262a72 72 0 0 1 72-72h284l148 148v424a72 72 0 0 1-72 72H302a72 72 0 0 1-72-72Z','url(#white)')+P('M586 190l148 148H626a40 40 0 0 1-40-40Z','#c2d0e6'))+
 R(300,300,200,34,17,'#5f7fb8')+''.join(R(300,y,w,26,13,'#cdd7e8') for y,w in((392,360),(452,300),(692,200)))+
 G(L('M712 706L826 820','url(#a)',74)+C(604,590,166,'#33405c')+C(604,590,126,'url(#g)'))+L('M530 566C540 526 570 506 604 504','#fff',24))

# --- toolbox
I['toolbox']=(['#ffcb5c','#c8501a'],lg('a','#ef4f3f','#b3202f')+lg('b','#ff7a62','#dc3c39'),
 G(L('M392 372v-60a60 60 0 0 1 60-60h120a60 60 0 0 1 60 60v60','#33405c',48)+R(164,360,696,430,76,'url(#a)')+P('M164 436a76 76 0 0 1 76-76h544a76 76 0 0 1 76 76v112H164Z','url(#b)'))+
 R(164,534,696,28,0,'#7f1424')+G(R(276,492,96,124,28,'url(#white)')+R(652,492,96,124,28,'url(#white)'),'filter="url(#ss)"')+R(442,640,140,30,15,'#fff','opacity=".35"'))

# --- tinker: three sliders
sl=''
for y,x,c in((330,646,'#ffc531'),(512,376,'#ff6f61'),(694,582,'#4fe0b0')):
    sl+=R(196,y-22,632,44,22,'#ffffff','opacity=".28"')+R(196,y-22,x-196,44,22,c)+G(C(x,y,80,'url(#white)')+C(x,y,32,c),'filter="url(#ss)"')
I['tinker']=(['#6a5cf5','#1e1457'],'',sl)

# --- store: a bag with a download arrow
I['store']=(['#4fd1ff','#0b3fae'],lg('a','#ff9a4a','#ee5a24'),
 G(L('M380 420V330a132 132 0 0 1 264 0v90','#ffffff',44))+G(P('M262 366h500c30 0 52 20 55 50l34 344c5 48-28 86-76 86H249c-48 0-81-38-76-86l34-344c3-30 25-50 55-50Z','url(#white)'))+
 L('M512 474v204M416 590l96 96l96-96','url(#a)',0)+L('M512 476V690M420 600L512 692L604 600','#ee5a24',56)+L('M392 768h240','#ee5a24',44)+C(380,436,20,'#a9bbd8')+C(644,436,20,'#a9bbd8'))

# --- library: a shelf of small tiles
_t=[('#ff6f61','#ffc531','#2fbf71'),('#2f7bf5','#7a5af8','#ff8a3d'),('#22b8cf','#e63967','#5a6fe0')]
I['library']=(['#63e0c8','#125a86'],'',G(R(206,206,612,612,128,'url(#white)'))+''.join(R(282+c*164,282+r*164,132,132,40,_t[r][c]) for r in range(3) for c in range(3)))

# --- sign: a seal with a pen stroke
_pts=' '.join(f"{'M' if i==0 else 'L'}{512+(286 if i%2 else 326)*math.sin(i*math.pi/16):.1f} {472-(286 if i%2 else 326)*math.cos(i*math.pi/16):.1f}" for i in range(32))+'Z'
I['sign']=(['#49d6a0','#0d4a6b'],lg('r','#ff8a5c','#d9402f')+lg('s','#ffffff','#dfe9f2'),
 G(P('M392 640L300 880L420 838L486 930L560 690Z','url(#r)')+P('M632 640L724 880L604 838L538 930L464 690Z','url(#r)'))+
 G(P(_pts,'url(#s)','stroke="#ffffff" stroke-width="26" stroke-linejoin="round"'))+C(512,472,222,'#e3f6ee')+
 L('M392 520C420 430 470 380 486 410C504 446 430 540 462 556C500 574 530 470 556 486C576 500 548 548 580 552C606 554 622 532 640 510','#0f7a5c',34))

# --- arcade: a game pad
I['arcade']=(['#a06bff','#e8447f'],lg('a','#ffffff','#dfe5f5'),
 G(P('M330 356H694C800 356 862 440 878 560C894 684 868 760 800 760C736 760 716 700 672 650H352C308 700 288 760 224 760C156 760 130 684 146 560C162 440 224 356 330 356Z','url(#a)'))+
 L('M338 444V572M274 508H402','#4b3a8f',46)+C(690,452,34,'#ff5d73')+C(690,564,34,'#2fbf71')+C(634,508,34,'#2f7bf5')+C(746,508,34,'#ffb52e'))

def svg(bg,ex,art,mode):
    b=''
    if mode=='full': b=f'<rect width="1024" height="1024" fill="url(#bg)"/><rect width="1024" height="1024" fill="url(#lit)"/>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{COMMON}{lg("bg",*bg,x1=.15,x2=.85)}{ex}</defs>{b}{art}</svg>'

# --- Kestrel OS itself: a hovering kestrel, wings spread, tail fanned
wing='M520 402C560 330 640 262 740 262C826 264 900 330 946 446C880 414 834 412 790 430C800 452 800 470 794 486C752 468 716 470 684 488C690 510 686 526 678 540C640 530 610 538 584 560C560 580 540 590 520 592Z'
half=P(wing,'url(#rust)')+P('M740 262C826 264 900 330 946 446C880 414 834 412 790 430C770 380 730 330 660 288C686 270 712 262 740 262Z','url(#slate)')+''.join(C(x,y,12,'#6d2812') for x,y in((620,390),(664,440),(604,470),(706,392)))
tail='M462 610L396 832C392 850 404 862 420 862H604C620 862 632 850 628 832L562 610Z'
KDEF=lg('rust','#ff9f5a','#d2552a')+lg('slate','#46587f','#26324f')+lg('tail','#9db4d6','#6c84ae')+'<clipPath id="t"><path d="'+tail+'"/></clipPath>'
def kestrel(): return G(f'<g clip-path="url(#t)">{P(tail,"url(#tail)")}{R(380,784,264,44,0,"#1d2740")}{R(380,828,264,40,0,"#ffffff")}{L("M512 640V880M468 640L446 880M556 640L578 880","#1d2740",7,"opacity=\'.35\'")}</g>'+half+f'<g transform="matrix(-1 0 0 1 1024 0)">{half}</g>'+
  P('M512 236C574 236 604 288 600 350C596 460 590 610 512 690C434 610 428 460 424 350C420 288 450 236 512 236Z','url(#cream)')+
  P('M512 236C574 236 604 288 600 344C570 330 556 320 540 330L512 350L484 330C468 320 454 330 424 344C420 288 450 236 512 236Z','url(#tail)')+
  ''.join(f'<path d="M{x} {y}v26" stroke="#8a4a2a" stroke-width="15" stroke-linecap="round"/>' for x,y in((480,450),(544,450),(512,490),(484,532),(540,532),(512,580)))+
  C(470,316,21,'#141b2e')+C(554,316,21,'#141b2e')+C(476,309,6,'#fff')+C(560,309,6,'#fff')+L('M462 344L456 386M562 344L568 386','#26324f',16)+P('M488 336C496 324 528 324 536 336C534 366 524 384 512 400C500 384 490 366 488 336Z','#ffc22e')+P('M500 372C504 384 508 392 512 400C516 392 520 384 524 372Z','#26324f'))

if __name__=='__main__':
    out=sys.argv[1]; os.makedirs(out,exist_ok=True)
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox']); pg=b.new_page(viewport={'width':1024,'height':1024})
        def shot(s,transparent=True):
            pg.set_content(f'<style>body{{margin:0}}svg{{display:block}}</style>{s}'); return Image.open(io.BytesIO(pg.screenshot(omit_background=transparent)))
        for k,(bg,ex,art) in I.items():
            shot(svg(bg,ex,art,'full')).convert('RGB').resize((360,360),Image.LANCZOS).save(f'{out}/KArt-{k}.png')
            shot(svg(bg,ex,art,'fg')).resize((360,360),Image.LANCZOS).save(f'{out}/KArt-{k}-fg.png')
        art=G(kestrel(),'transform="translate(512 512) scale(1.0) translate(-512 -548)"')
        ap=out+'/app'; os.makedirs(ap,exist_ok=True)
        sun=C(512,470,330,'#fff','opacity=".12"')+C(512,470,236,'#fff','opacity=".12"')
        shot(svg(['#1f6fe0','#3fb4f0','#a5ecf5'],KDEF,sun+art,'full')).convert('RGB').save(ap+'/AppIcon1024.png')
        shot(svg(['#1a2442','#0a0e1c'],KDEF.replace('#46587f','#8aa3d6').replace('#26324f"/></linearGradient><linearGradient id="tail"','#5a72a8"/></linearGradient><linearGradient id="tail"'),sun+art,'full')).convert('RGB').save(ap+'/AppIconDark1024.png')
        g=shot(svg(['#000','#000'],KDEF.replace('#46587f','#a9b8d8').replace('#26324f','#8193b8'),art,'fg')); bk=Image.new('RGBA',g.size,(0,0,0,255)); bk.alpha_composite(g); bk.convert('L').convert('RGB').save(ap+'/AppIconTinted1024.png')
        b.close()
    # contact sheet
    from PIL import ImageDraw
    ids=list(I); W=6; S=190; sh=Image.new('RGB',(W*S+20,((len(ids)+W-1)//W)*S*1+20+0),(38,60,96))
    m=Image.new('L',(720,720),0); ImageDraw.Draw(m).rounded_rectangle((0,0,719,719),172,fill=255); m=m.resize((160,160))
    for i,k in enumerate(ids):
        sh.paste(Image.open(f'{out}/KArt-{k}.png').resize((160,160),Image.LANCZOS),(20+i%W*S,20+i//W*S),m)
    sh.save('/tmp/sheet.png')
    s2=Image.new('RGB',(1560,520),(200,205,215))
    m2=m.resize((480,480))
    for i,n in enumerate(('AppIcon1024','AppIconDark1024','AppIconTinted1024')): s2.paste(Image.open(f'{ap}/{n}.png').resize((480,480)),(20+i*520,20),m2)
    c=(38,60,96)
    d=Image.new('RGB',(W*S+20,((len(ids)+W-1)//W)*S+20),(120,140,170))
    for i,k in enumerate(ids):
        f=Image.open(f'{out}/KArt-{k}.png').convert('RGB'); t=[int(v*.24) for v in f.getpixel((180,5))]; u=[int(v*.24) for v in f.getpixel((180,355))]
        g=Image.new('RGB',(1,2)); g.putpixel((0,0),tuple(t)); g.putpixel((0,1),tuple(u)); g=g.resize((160,160),Image.BILINEAR).convert('RGBA')
        g.alpha_composite(Image.open(f'{out}/KArt-{k}-fg.png').resize((160,160),Image.LANCZOS)); d.paste(g.convert('RGB'),(20+i%W*S,20+i//W*S),m)
    d.save('/tmp/dark.png')
    s2.save('/tmp/main.png')
