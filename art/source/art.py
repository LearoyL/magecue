import numpy as np, struct, os
from PIL import Image, ImageDraw, ImageFont
H=os.path.expanduser('~/art'); OUT=H+'/out'; S=4; N=256
yy,xx=np.mgrid[0:N*S,0:N*S].astype(np.float32); X=(xx+.5)/S-128; Y=(yy+.5)/S-128
def oct_(h,c,X=X,Y=Y):
    ax,ay=abs(X),abs(Y); return np.maximum(np.maximum(ax,ay)-h,(ax+ay-(2*h-c))/2**.5)
cov=lambda d:np.clip(.5-d*S,0,1)
ring=lambda a,b:cov(a)*(1-cov(b))
def down(a): return a.reshape(a.shape[0]//S,S,a.shape[1]//S,S,-1).mean((1,3))
def tex(rgb,a,bleed):
    """straight alpha, supersampled; transparent pixels keep `bleed` so edges never fringe"""
    a=a[...,None]; rgb=np.broadcast_to(np.asarray(rgb,np.float32),a.shape[:2]+(3,))
    A=down(a); P=down(rgb*a); rgb=np.where(A>1e-4,P/np.maximum(A,1e-4),np.asarray(bleed,np.float32))
    return Image.fromarray((np.clip(np.dstack([rgb,A]),0,1)*255+.5).astype(np.uint8),'RGBA')
def tga(im,name):
    w,h=im.size; a=np.asarray(im)[::-1,:,[2,1,0,3]]
    open(f'{OUT}/{name}.tga','wb').write(struct.pack('<BBBHHBHHHHBB',0,0,2,0,0,0,0,0,w,h,32,8)+a.tobytes())
T={}
W=(1,1,1); D=(.04,.04,.06)
# --- 256 set: icon window is the middle 128 px
win,outer=oct_(63,14),oct_(77,20)
L=np.clip(.5-Y/150-X/400,0,1)
steel=np.clip(.13+.20*L,0,1)
hi=ring(oct_(75.5,19.4),oct_(74,18.8))*np.clip(-Y/60,0,1)*.45; lo=ring(oct_(65,14.8),oct_(63.4,14.2))*np.clip(Y/60,0,1)*.35
chan=ring(oct_(72.8,18.3),oct_(66.4,15.8))
g=steel*(1-chan*.75)+hi+lo
rgb=np.dstack([g*.94,g*.95,g*1.12]); key=cov(outer)-cov(oct_(75.8,19.6)); rgb=rgb*(1-key[...,None])
sh=np.clip(1-np.maximum(outer,0)/9,0,1)**2*.55
a=np.maximum(cov(outer),sh)*(1-cov(win)); rgb=rgb*(cov(outer)[...,None])
T['icon_border']=tex(rgb,a,(0,0,0))
c2=ring(oct_(72.2,18.1),oct_(67,16))
T['icon_sweep']=tex(W,c2,W)
T['icon_mask']=tex(W,cov(oct_(64,14)),W)
d=np.maximum(outer,0); inn=np.maximum(-oct_(64,14),0)
gl=np.where(outer>0,np.exp(-d/13)*np.clip((126-np.maximum(abs(X),abs(Y)))/22,0,1),np.where(oct_(64,14)<0,np.exp(-inn/7)*.75,1))
T['icon_glow']=tex(W,gl,W)
def poly(shapes):
    im=Image.new('L',(N*S,N*S)); dr=ImageDraw.Draw(im)
    for p in shapes: dr.polygon([((x+128)*S,(y+128)*S) for x,y in p],fill=255)
    return np.asarray(im,np.float32)/255
rot=lambda p,k:[(x,y) if k==0 else (-y,x) if k==1 else (-x,-y) if k==2 else (y,-x) for x,y in p]
def shaded(shapes,light,key=2.2):
    m=np.zeros_like(X); s=np.zeros_like(X)
    for p,v in zip(shapes,light): q=poly([p]); m=np.maximum(m,q); s=np.where(q>.5,v,s)
    im=Image.fromarray((m*255).astype(np.uint8)); from PIL import ImageFilter
    big=np.asarray(im.resize((512,512)).filter(ImageFilter.MaxFilter(int(key*2)*2+1)).resize((N*S,N*S)),np.float32)/255
    return s,m,big
# burst: a long blade on each corner, two facets each, silhouette turns from square to star
sh_,li=[],[]
for k in range(4):
    for p,v in (([(56,-80),(69,-69),(118,-118)],1.),([(80,-56),(69,-69),(118,-118)],.62),
                ([(38,-80),(54,-80),(80,-104)],.8),([(80,-38),(80,-54),(104,-80)],.7)):
        sh_.append(rot(p,k)); li.append(v)
s,m,big=shaded(sh_,li); clear=1-cov(oct_(76,20)); 
rg=np.repeat((s*m)[...,None],3,2); T['icon_burst']=tex(rg,np.maximum(m,big*.9)*clear,(0,0,0))
# proc: paired chevrons left and right pointing in; keeps its shape where additive glow washes out
sh_,li=[],[]
for sx in (-1,1):
    for o,v in ((84,1.),(100,.75)):
        sh_+= [[(sx*o,0),(sx*(o+17),-22),(sx*(o+26),-22),(sx*(o+10),0)],[(sx*o,0),(sx*(o+17),22),(sx*(o+26),22),(sx*(o+10),0)]]; li+=[v,v*.8]
s,m,big=shaded(sh_,li); T['icon_proc']=tex(np.repeat((s*m)[...,None],3,2),np.maximum(m,big*.9),(0,0,0))
# blocked: slash clipped to the icon window
q=abs((X+Y)/2**.5); w=cov(oct_(63,14)); s=cov(q-6); T['icon_blocked']=tex(np.repeat(s[...,None],3,2),np.maximum(s,cov(q-9.5)*.95)*w,(0,0,0))
# --- key plate 128x64
n=(slice(96*S,160*S),slice(64*S,192*S)); x,y=X[n],Y[n]
def pl(w,h,c): ax,ay=abs(x),abs(y); return np.maximum(np.maximum(ax-w,ay-h),(ax+ay-(w+h-c))/2**.5)
o=cov(pl(61,29,12)); i=cov(pl(58,26,11)); f=cov(pl(55.5,23.5,10))
v=(i-f)*(.50-.25*y/26)+f*(.075-.02*y/26); T['key_plate']=tex(np.dstack([v,v,v*1.15]),o*.97,(0,0,0))
# --- pips 64x64 diamonds
n=(slice(96*S,160*S),)*2; x,y=X[n],Y[n]; dd=(abs(x)+abs(y)*.86)/1.32
o=cov(dd-20); r=cov(dd-17.5); f=cov(dd-13)
v=(r-f)*.42+f*.07; T['pip_empty']=tex(np.dstack([v,v,v*1.15]),o*.97,(0,0,0))
face=np.where(x+y<0,np.where(x<0,1.,.9),np.where(x<0,.78,.62)); T['pip_full']=tex(np.repeat((face*r)[...,None],3,2),o,(0,0,0))
for k,im in T.items(): tga(im,k)
# ================= stand-in spell paintings (mockup only, except the addon icon) =================
def paint(kind,sz=256):
    y,x=np.mgrid[0:sz,0:sz].astype(np.float32); x=(x+.5)/sz*2-1; y=(y+.5)/sz*2-1; r=np.hypot(x,y)+1e-4; t=np.arctan2(y,x)
    nz=sum(np.sin(x*a+y*b+p)/k for k,(a,b,p) in enumerate([(5,3,1),(-7,6,2),(11,9,.4),(-15,13,3),(21,-17,5)],1))
    G=lambda d,w:np.exp(-(d/w)**2); c=lambda *v:np.array(v,np.float32); 
    ar,hot=c(.62,.18,1.),c(1.,.75,1.); fi,fh=c(1.,.33,.04),c(1.,.86,.42); ic,ih=c(.12,.5,1.),c(.8,.97,1.)
    o=np.zeros((sz,sz,3),np.float32); add=lambda m,col:o.__iadd__(m[...,None]*col)
    def seg(ax,ay,bx,by):
        u=np.clip(((x-ax)*(bx-ax)+(y-ay)*(by-ay))/((bx-ax)**2+(by-ay)**2),0,1); return np.hypot(x-ax-u*(bx-ax),y-ay-u*(by-ay)),u
    if kind=='blast':
        add(.35+.12*nz*G(r,.9),c(.16,.04,.34)); add(np.abs(np.cos(t*4+.4))**14*G(r,.85),ar*1.1); add(np.abs(np.cos(t*4+1.2+nz*.15))**30*G(r,.6),hot*.8); add(G(r,.42),ar*1.3); add(G(r,.2),hot*1.4); add(G(r-.62,.04)*.5,ar)
    if kind=='missiles':
        add(.3+.1*nz,c(.10,.05,.36))
        for q in ((-.75,.35,.35,-.65),(-.8,.85,.62,-.2),(-.2,.9,.75,.35)):
            d,u=seg(*q); add(G(d,.05+.09*u)*u**1.3,ar*1.6); add(G(d,.02+.05*u)*u**2,hot*1.5); add(G(np.hypot(x-q[2],y-q[3]),.15),hot*1.1)
    if kind=='pyro':
        cx,cy=x-.15,y-.12; R=np.hypot(cx,cy); d,u=seg(-.95,-.9,.15,.12); add(.3+.1*nz,c(.32,.05,.02)); add(G(d+.07*nz,.12+.34*u)*u,fi*1.3); add(G(R+.05*nz,.5),fi*1.2); add(G(R+.05*nz,.29),fh*1.3); add(G(R-.52+.04*nz,.05)*.7,fh)
    if kind=='fireblast':
        add(.3+.1*nz,c(.35,.06,.02)); fl=np.abs(x+.12*np.sin(y*7))-.42*np.clip((y+.85)/1.3,0,1)**.8; add(np.clip(-fl*4,0,1)*np.clip(1.1-y,0,1),fi*1.4); add(np.clip(-(fl+.16)*5,0,1)*np.clip((y+.3)*2,0,1),fh*1.2)
    if kind=='wrath':
        add(.3+.1*nz,c(.20,.03,.26)); add(G(x+.03*nz,.16),ar*1.6); add(G(x,.06),hot*1.6)
        for h,w in ((.5,.62),(.05,.42)): add(G(np.hypot(x/w,(y-h)/(.3*w/.62))-1,.13),c(1,.35,.9))
    if kind=='power':
        add(.3+.08*nz,c(.12,.05,.30)); add(G(r-.68,.05),hot); add(G(r-.68,.16)*.6,ar)
        for k in range(3):
            A=k*2.0944-1.5708; B=A+2.0944; d,_=seg(.66*np.cos(A),.66*np.sin(A),.66*np.cos(B),.66*np.sin(B)); add(G(d,.045),c(.95,.6,1.)); add(G(d,.13)*.5,ar)
        add(G(r,.2),hot*1.2)
    if kind=='pom':
        add(.3+.08*nz,c(.05,.10,.34)); sp=np.cos(t*2-r*9); add(np.clip(sp,0,1)**3*G(r,.72),c(.35,.6,1.)*1.4); add(G(r,.22),ih*1.3)
    if kind=='frostbolt':
        add(.3+.08*nz,c(.03,.12,.34)); d,u=seg(-.9,.9,.6,-.6); add(G(d,.05+.3*u)*u,ic*1.2); e=np.abs((x+y)/1.41)*2.6+np.abs((x-y)/1.41-.35); add(np.clip((.62-e)*9,0,1)*(.7+.3*((x+y)>0)),ih)
    if kind=='lance':
        add(.3+.08*nz,c(.03,.14,.36))
        for k in (-.42,0,.42): e=np.abs(x-k)*4.5+np.abs(y+.1-abs(k)*.7)*.95; add(np.clip((.62-e)*9,0,1)*(.65+.35*(x>k)),ih); add(G(np.abs(x-k),.14)*.35,ic)
    o=1-np.exp(-1.5*np.clip(o,0,None)); o*=np.clip(1.25-.45*r**2,0,1)[...,None]
    return Image.fromarray((np.clip(o,0,1)*255).astype(np.uint8))
def bl(dst,im,x,y,tint=(1,1,1),alpha=1,add=False):
    """WoW-style layer: vertex colour multiply, then BLEND or ADD, centred at x,y"""
    w,h=im.size; x0,y0=round(x-w/2),round(y-h/2); H_,W_=dst.shape[:2]
    a0,b0,a1,b1=max(0,x0),max(0,y0),min(W_,x0+w),min(H_,y0+h)
    if a1<=a0 or b1<=b0:return
    s=np.asarray(im.convert('RGBA'),np.float32)[b0-y0:b1-y0,a0-x0:a1-x0]/255; al=s[...,3:]*alpha; c=s[...,:3]*np.array(tint,np.float32); r=dst[b0:b1,a0:a1]
    r[...]=np.clip(r+c*al,0,1) if add else r*(1-al)+c*al
hx=lambda h:tuple(int(h[i:i+2],16)/255 for i in (1,3,5))
SPEC=dict(arcane=hx('#C98BFF'),fire=hx('#FF8A3D'),frost=hx('#63CCFF')); GOLD=hx('#FFD25A'); RED=hx('#FF5548')
RS=Image.LANCZOS; P={}
def pic(k):
    if k not in P:P[k]=paint(k)
    return P[k]
def button(dst,cx,cy,u,spell,tint,state='press',key=None,sweep=None,dim=1.):
    """u = icon size in px"""
    F=lambda n:T[n].resize((round(2*u),)*2,RS); st={'burst':GOLD,'blocked':RED}.get(state,tint)
    if state in('proc','burst'): bl(dst,F('icon_glow'),cx,cy,st,.95,True)
    if state=='burst': bl(dst,F('icon_burst'),cx,cy,GOLD)
    if state=='proc': bl(dst,F('icon_proc'),cx,cy,tuple(.45+.55*v for v in tint))
    ic=pic(spell); m=int(256*.07); ic=ic.crop((m,m,256-m,256-m)).resize((round(2*u),)*2,RS)
    full=Image.new('RGBA',(round(2*u),)*2); ii=ic.resize((round(u),)*2,RS); full.paste(ii,(round(u/2),)*2)
    if state=='blocked': g=np.asarray(full.convert('L'),np.float32)*.6; full=Image.merge('RGB',[Image.fromarray(g.astype(np.uint8))]*3)
    full=full.convert('RGBA'); full.putalpha(F('icon_mask').getchannel('A')); bl(dst,full,cx,cy,(dim,)*3)
    if state=='blocked': bl(dst,F('icon_blocked'),cx,cy,RED)
    bl(dst,F('icon_border'),cx,cy)
    sw=F('icon_sweep'); bl(dst,sw,cx,cy,st,.3 if sweep is not None else (1 if dim==1 else .45))
    if sweep is not None:
        w=sw.size[0]; mk=Image.new('L',(w,w)); ImageDraw.Draw(mk).pieslice((-w,-w,2*w,2*w),-90+360*(1-sweep),270,fill=255)
        q=sw.copy(); q.putalpha(Image.fromarray(np.minimum(np.asarray(sw.getchannel('A')),np.asarray(mk)))); bl(dst,q,cx,cy,st)
    if key:
        pw=(.875 if len(key)<3 else 1.05)*u; bl(dst,T['key_plate'].resize((round(pw),round(.4375*u)),RS),cx,cy+.60*u); text(dst,cx,cy+.60*u,key,.40*u)
def text(dst,cx,cy,s,px,col=(1,1,1)):
    f=ImageFont.truetype(H+'/font/BarlowCondensed-Bold.ttf',round(px)); im=Image.new('RGBA',(round(px*len(s)+20),round(px*2)),(255,255,255,0)); ImageDraw.Draw(im).text((im.width/2,im.height/2-px*.35),s,font=f,fill=(255,)*4,anchor='mt'); 
    b=im.getchannel('A').getbbox(); im=im.crop(b); bl(dst,im,cx,cy,col)
def pips(dst,cx,cy,u,n,tint,tot=4):
    for k in range(tot): x=cx+(k-(tot-1)/2)*.25*u; bl(dst,T['pip_full' if k<n else 'pip_empty'].resize((round(.375*u),)*2,RS),x,cy-.79*u,tint if k<n else (1,1,1))
# addon icon
d=np.zeros((256,256,3),np.float32); d[:]=(.05,.04,.09); button(d,128,128,176,'blast',SPEC['arcane'],'press')
ai=Image.fromarray((d*255).astype(np.uint8)).crop((0,0,256,256)).resize((64,64),RS).convert('RGBA'); T['addon_icon']=ai; tga(ai,'addon_icon')
