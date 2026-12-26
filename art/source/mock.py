from art import *
from PIL import ImageFilter
REAL=dict(blast='Spell_Arcane_Blast',missiles='Spell_Nature_StarFall',wrath='Ability_Mage_NetherWindPresence',power='Spell_Nature_Lightning',pom='Spell_Nature_EnchantArmor',evocation='Spell_Nature_Purge',explosion='Spell_Nature_WispSplode',gem='INV_Misc_Gem_Ruby_01')
for k,v in REAL.items(): P[k]=Image.open(f'{H}/icons/{v}.png').convert('RGB').resize((256,256),RS)  # the game's own icons: mockup only, never shipped
M='/home/user/mockup/project/img2'; os.makedirs(M,exist_ok=True)
A,F_,I_=SPEC['arcane'],SPEC['fire'],SPEC['frost']
sv=lambda d,n,q=90:Image.fromarray((np.clip(d,0,1)*255+.5).astype(np.uint8)).save(f'{M}/{n}.jpg',quality=q,subsampling=0)
def small(d,x,y,u,spell,key,on,ready):
    """cooldown strip button, same rules as Display.lua"""
    c=d.copy(); button(c,x,y,u,spell,GOLD,'burst' if on else 'press')
    if not ready:
        g=c.copy(); h=int(u/2)-2; r=c[int(y)-h:int(y)+h,int(x)-h:int(x)+h]; r[:]=r.mean(2,keepdims=True)
    al=1 if on else .6 if ready else .3; d[:]=d*(1-al)+c*al
    if key: text(d,x,y+.89*u,key,.54*u,tuple(v*(1 if on else .75) for v in (.95,.9,.75)))
def display(d,cx,cy,u,main,nxt,use,used,tint,state,key,n,sw=None):
    button(d,cx,cy,u,main,tint,state,key,sw); pips(d,cx,cy,u,n,tint)
    if nxt: button(d,cx+1.52*u,cy+.10*u,.5625*u,nxt[0],tint,dim=.72); text(d,cx+1.52*u,cy+.60*u,nxt[1],.27*u,(.86,.86,.92))
    for on in (0,1):
        for k,(s,kk) in enumerate((('power','F1'),('pom','F2'),('gem',None),('evocation','F3'))):
            if (s==use)==bool(on): small(d,cx+(k-1.5)*.625*u,cy+1.32*u,.4375*u,s,kk,s==use,s not in used)
# scene, painted at 2x
W_,H_=2560,1440; rng=np.random.default_rng(4)
y,x=np.mgrid[0:H_//4,0:W_//4].astype(np.float32); x=x/(W_/4)*2-1; y=y/(H_/4)
b=np.zeros(x.shape+(3,),np.float32)+np.array((.030,.035,.07)); 
def ad(m,c): b.__iadd__(m[...,None]*np.array(c,np.float32))
ad(np.exp(-(x/.62)**2-((y-.40)/.38)**2),(.20,.13,.30)); ad(np.exp(-(x/.3)**2-((y-.34)/.26)**2),(.22,.18,.32)); ad(np.exp(-((y-.70)/.07)**2)*np.exp(-(x/1.)**2),(.09,.10,.17))
bg=Image.fromarray((np.clip(b,0,1)*255).astype(np.uint8)).resize((W_,H_),Image.BICUBIC)
def layer(polys,col,blur=0):
    global bg
    m=Image.new('L',(W_,H_)); q=ImageDraw.Draw(m)
    for p in polys: q.polygon(p,fill=255)
    if blur:m=m.filter(ImageFilter.GaussianBlur(blur))
    bg.paste(Image.new('RGB',(W_,H_),col),(0,0),m)
def pillar(cx,w,top,bot): return [(cx-w*.8,top),(cx+w*.8,top),(cx+w*.62,top+90),(cx+w*.55,bot-80),(cx+w,bot),(cx-w,bot),(cx-w*.55,bot-80),(cx-w*.62,top+90)]
layer([pillar(c,60,0,1010) for c in(700,960,1600,1860)],(32,27,52),5)
mir=lambda p:p+[(2560-a,b) for a,b in p[::-1]]
boss=mir([(1280,330),(1235,322),(1215,350),(1160,300),(1090,210),(1100,310),(1150,385),(1205,420),(1195,470),(1120,455),(1010,480),(965,560),(985,600),(935,700),(900,850),(870,900),(905,955),(960,935),(985,870),(1040,730),(1090,660),(1110,760),(1080,880),(1090,1010),(1240,1015),(1262,900),(1280,860)])
layer([boss],(17,14,30),2)
layer([pillar(c,110,-20,1160) for c in(330,2230)],(17,16,31),3)
layer([[(0,1010),(500,985),(1280,1003),(2060,985),(2560,1010),(2560,1440),(0,1440)]],(24,23,40),6)
layer([[(0,0),(170,0),(130,500),(180,1440),(0,1440)],[(2560,0),(2390,0),(2440,600),(2370,1440),(2560,1440)]],(7,7,14),4)
mage=[(1280,868),(1264,890),(1258,915),(1232,925),(1248,934),(1240,948),(1222,975),(1226,1040),(1212,1140),(1204,1172),(1356,1172),(1348,1140),(1334,1040),(1338,975),(1320,948),(1312,934),(1328,925),(1302,915),(1296,890)]
layer([mage,[(1366,860),(1374,860),(1378,1175),(1370,1175)],[(1330,985),(1374,975),(1374,992),(1334,1010)]],(8,8,16),1)
d=np.asarray(bg,np.float32).copy()/255
def glow(cx,cy,r,c,p=2):
    R=int(r*3); y0,y1,x0,x1=cy-R,cy+R,cx-R,cx+R; yy_,xx_=np.mgrid[y0:y1,x0:x1]; d[y0:y1,x0:x1]+=(np.exp(-((xx_-cx)**2+(yy_-cy)**2)/r**2)[...,None]*np.array(c)).astype(np.float32)
for ex in(1262,1298): glow(ex,382,7,(1,.55,.25)); glow(ex,382,22,(.45,.14,.05))
glow(1370,850,11,(1,.8,1)); glow(1370,850,60,(.30,.12,.42))
d+=rng.normal(0,.006,d.shape[:2])[...,None]; d=np.clip(d,0,1).astype(np.float32); sv(d,'scene',88)
cx,cy=1280,1090+135; box=(cy-190,min(1440,cy+250),cx-330,cx+400)
steps=[('blast','1','press',0,('blast','1'),None,()),('blast','1','press',1,('blast','1'),None,()),('missiles','3','proc',2,('blast','1'),None,()),
('blast','1','press',2,('blast','1'),None,()),('blast','1','press',3,('wrath','2'),'power',()),('wrath','2','press',4,None,'pom',('power',))]
cy=1090+110; box=(980,1440,950,1680)
for i,(s,k,st,n,nx,use,used) in enumerate(steps):
    c=d.copy()[box[0]:box[1],box[2]:box[3]]; display(c,1280-box[2],cy-box[0],128,s,nx,use,used,A,st,k,n,0); sv(c,f'step{i}',92)
for n,t in(('v',A),('g',GOLD)):
    z=T['icon_sweep'].resize((256,256),RS); q=np.asarray(z).copy(); q[...,:3]=[int(v*255) for v in t]; Image.fromarray(q).save(f'{M}/sweep_{n}.png')
# states + backgrounds + specs, 2x
def panel(w,h,kind):
    y,x=np.mgrid[0:h,0:w].astype(np.float32); x/=w; y/=h; n=sum(np.sin(x*a+y*b)/k for k,(a,b) in enumerate([(9,5),(-17,11),(31,-23),(47,39)],1))[...,None]*.02
    c={'dark':((.06,.06,.10),(.10,.09,.15)),'snow':((.80,.87,.95),(.93,.95,.98)),'lava':((.55,.17,.05),(.86,.42,.10)),'grass':((.22,.36,.14),(.40,.52,.22))}[kind]
    return (np.array(c[0])*(1-y[...,None])+np.array(c[1])*y[...,None]+n).astype(np.float32)
P4=[('blast','1','press',2,.6),('missiles','3','proc',4,None),('power','F1','burst',4,None),('wrath','2','blocked',4,None)]
for (s,k,st,n,sw) in P4:
    c=panel(560,560,'dark'); button(c,280,280,200,s,A,st,k,sw); pips(c,280,280,200,n,A); sv(c,'state_'+st)
for kd in('snow','lava','grass'):
    c=panel(1136,300,kd)
    for i,(s,k,st,n,sw) in enumerate(P4): X_=142+i*284; button(c,X_,150,128,s,A,st,k,sw); pips(c,X_,150,128,n,A)
    sv(c,'on_'+kd)
for s in ('blast','missiles','wrath','power','pom','evocation','explosion'):
    c=panel(320,320,'dark'); button(c,160,160,150,s,GOLD if s in('power','pom','evocation') else A); sv(c,'spell_'+s)
