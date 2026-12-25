"""Tranh lớn của các màn Vô Tận: 4 vũ khí tung đòn (thẻ chọn vũ khí, tổng kết), chân dung Boss, Foxy tách nền (gục ngã / tổng kết),
đèn lồng. Ghép ảnh model thật (tools/build_endless_card_shots.gd), nét cọ như paint.py.
python card_art.py <thư mục ảnh model> <thư mục ra> [tên…]"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from paint import *
def png(a): return Image.fromarray((np.clip(a,0,1)*255).astype('uint8'))
def fade(m0=.5,k=.1): y,x=np.mgrid[0:W,0:W]/W; return np.clip((m0-np.hypot(x-.5,y-.5))/k,0,1)[...,None]
def leaves(n,seed,cols,r0=.2,r1=.48,z=(9,17)):
    """lá / cánh hoa bay quanh tâm"""
    R=random.Random(seed); S=3; im=Image.new('RGBA',(W*S,W*S),(0,0,0,0)); d=ImageDraw.Draw(im)
    for _ in range(n):
        t,r,s,a=R.uniform(0,6.3),R.uniform(r0,r1)*W,R.uniform(*z)*S,R.uniform(0,6.3); cx,cy=(W/2+r*math.cos(t))*S,(W/2+r*math.sin(t))*S; q=[(s*math.cos(u),s*.42*math.sin(u)*(1-.35*math.cos(u))) for u in (i*.35 for i in range(18))]
        d.polygon([(cx+x*math.cos(a)-y*math.sin(a),cy+x*math.sin(a)+y*math.cos(a)) for x,y in q],fill=R.choice(cols)+(255,))
    return np.asarray(im.resize((W,W),Image.LANCZOS))/255.
def slash(cx,cy,r,a0,a1,th,c):
    """vệt chém lưỡi liềm: dày giữa, nhọn hai đầu, mép ngoài sáng gắt"""
    y,x=np.mgrid[0:W,0:W]+.5; q=np.hypot(x-cx,y-cy); t=(np.degrees(np.arctan2(cy-y,x-cx))-a0)%360/(a1-a0); w=th*np.sin(np.pi*np.clip(t,0,1))**.7*(t<=1); u=(r-q)/np.maximum(w,1e-3); m=((u>=0)&(u<=1)&(w>1)).astype(float); m=ni.gaussian_filter(m*(1-u.clip(0,1))**1.3,.8); return m[...,None]*hx(c)+ni.gaussian_filter((np.abs(u-.04)<.06)*(w>3)*1.,1)[...,None]
def star(cx,cy,r,n,seed,k=.32):
    R=random.Random(seed); S=3; im=Image.new('L',(W*S,W*S),0); P=[]
    for i in range(n*2): t=math.pi*i/n; q=r*(R.uniform(.7,1.1) if i%2==0 else k); P.append(((cx+q*math.cos(t))*S,(cy+q*math.sin(t))*S))
    ImageDraw.Draw(im).polygon(P,fill=255); return np.asarray(im.resize((W,W),Image.LANCZOS))/255.
def cracks(cx,cy,seed,c):
    """đất nứt tỏa ngang từ chỗ búa đập"""
    R=random.Random(seed); s=[]
    for i in range(11):
        t=math.pi*2*i/11+R.uniform(-.2,.2); x,y=cx,cy; L=R.uniform(110,215); w=9
        for k in range(6): nx,ny=x+math.cos(t+R.uniform(-.5,.5))*L/6,y+math.sin(t+R.uniform(-.5,.5))*L/6*.34; s.append(((x,y),(nx,ny),w,c)); x,y=nx,ny; w*=.72
    return lines(s)
def rocks(seed,cx,cy,n=11):
    R=random.Random(seed); S=3; im=Image.new('RGBA',(W*S,W*S),(0,0,0,0)); d=ImageDraw.Draw(im)
    for _ in range(n):
        t=R.uniform(.25,2.9); r=R.uniform(70,205); x,y,s=(cx+r*math.cos(t))*S,(cy-r*math.sin(t)*.95)*S,R.uniform(8,21)*S; P=[(x+s*math.cos(u)*R.uniform(.7,1.1),y+s*math.sin(u)*R.uniform(.6,1)) for u in (i*1.05 for i in range(6))]
        d.polygon(P,fill=(74,58,54,255),outline=(30,18,14,255)); d.polygon([(a*.55+x*.45-s*.12,b*.55+y*.45-s*.2) for a,b in P],fill=(132,108,96,255))
    return np.asarray(im.resize((W,W),Image.LANCZOS))/255.
# vũ khí → góc xoay, cỡ, dời (px), độ sáng, màu quầng (sáng, đậm), hiệu ứng cộng sáng, vật bay (lá, cánh hoa, đá)
HERO={
 'Sword':(48,.98,(0,0),1.1,('#c8ff9a','#38c060'),lambda:slash(70,452,430,4,74,58,'#4cff7a')+slash(70,452,352,14,64,26,'#a0ffb0')*.7,lambda:leaves(16,3,[(120,200,70),(70,150,50),(190,220,90)])),
 'Fan':(162,.88,(0,0),1.06,('#fff0a0','#f0a830'),lambda:swoosh(((14,430,500,390,.35),(40,140,480,150,-.32),(6,300,130,50,-.3),(500,300,380,480,.3)),(255,246,205),11),lambda:leaves(22,5,[(255,150,160),(255,190,190),(240,110,130)],z=(7,13))),
 'Gun':(24,.74,(-22,18),1.5,('#fff2b0','#20b0a0'),lambda:star(424,140,88,9,4)[...,None]*hx('#ff9a20')+star(424,140,54,9,9)[...,None]*hx('#ffffff')+sparks(424,140,70,-20,100,110,8,((255,255,230),(255,220,120),(255,150,40)),24,3),None),
 'Hammer':(-52,.84,(-6,-34),1.12,('#ffe080','#f05a18'),lambda:cracks(318,424,6,(255,150,40))+cracks(318,424,16,(255,110,20))*.8+sparks(318,418,90,10,170,210,9,((255,250,210),(255,170,60),(230,80,20)),50,3),lambda:rocks(12,318,424,15))}
def weapon(src,n):
    """→ (vũ khí tách nền, viền tối mảnh + viền sáng màu vùng đất · lớp hiệu ứng phía sau)"""
    rot,f,(ox,oy),g,(c2,c1),fx,fly=HERO[n]; im=Image.open(f'{src}/{n}.png').convert('RGBA').rotate(rot,Image.BICUBIC,expand=True); im=im.crop(im.getbbox()); k=W*f/max(im.size); im=im.resize((round(im.width*k),round(im.height*k)),Image.LANCZOS); o=Image.new('RGBA',(W,W),(0,0,0,0)); o.paste(im,((W-im.width)//2+ox,(W-im.height)//2+oy))
    a=np.asarray(o)/255.; al=a[...,3:]; c=kuwa(np.clip(a[...,:3]*g,0,1),2); rim=np.clip(al-np.roll(ni.gaussian_filter(al,(4,4,0)),(7,-6),(0,1)),0,1)*al; c=screen(c,rim*hx(c2)*.9); bl=ni.gaussian_filter(c,(2,2,0)); c=np.clip(c+(c-bl)*.6,0,1)
    ln=dil(al[...,0],4); sh=np.clip(ni.gaussian_filter(np.roll(ln,12,0),(9,9,0)),0,1)*.55; A=ln+sh*(1-ln); C=(hx('#1a0a06')*(1-al)+c*al)*ln; front=png(np.dstack([C/np.maximum(A,1e-4),A]))
    y,x=np.mgrid[0:W,0:W]/W; gl=np.clip(ni.gaussian_filter(al,(34,34,0))*.9+np.exp(-(np.hypot(x-.5,y-.5)/.26)**2)[...,None]*.7,0,1); e=np.clip(bloom(fx(),1),0,1); q=e.max(-1,keepdims=True); L=screen(hx(c1)*gl,e); A=np.maximum(gl*.9*fade(),q); y,x=np.mgrid[0:W,0:W]/W; b=np.clip(np.minimum(np.minimum(x,1-x),np.minimum(y,1-y))/.03,0,1)[...,None]; A=A*b; C=np.maximum(screen(hx(c1)*gl*fade(),e),0)*b
    if fly: b=fly(); C=C*(1-b[...,3:])+b[...,:3]*b[...,3:]; A=A+(1-A)*b[...,3:]
    return front,png(np.dstack([C/np.maximum(A,1e-3),A]))
# Boss → tâm + cỡ khung cắt (theo ảnh model), nền tối / sáng
BOSS={'elderroot':(.5,.62,.5,'#0c3a20','#5ae090'),'pharaoh':(.42,.42,.46,'#5a3208','#ffd060'),'mire':(.36,.42,.62,'#04343a','#40e0c0'),'dragon':(.42,.42,.6,'#5a1404','#ffa040')}
def boss(src,n,out=256):
    """chân dung tròn trong viền vàng vát"""
    cx,cy,s,c0,c1=BOSS[n]; im=Image.open(f'{src}/{n}.png').convert('RGBA'); w=im.width; p=im.crop(tuple(round(v*w) for v in (cx-s/2,cy-s/2,cx+s/2,cy+s/2))).resize((W,W),Image.LANCZOS); y,x=(np.mgrid[0:W,0:W]-W/2+.5)/(W/2); r=np.hypot(x,y); a=np.asarray(p)/255.; g=np.clip(1-r,0,1)[...,None]
    b=hx(c0)*(1-g)+hx(c1)*g; b=b*(1-a[...,3:])+kuwa(np.clip(a[...,:3]*1.15,0,1),3)*a[...,3:]; b=b*(1-.55*np.clip((r-.6)/.3,0,1))[...,None]; m=lambda q:np.clip((q-r)*W/2/1.4+.5,0,1)[...,None]; lt=np.clip(.55-(x+y*1.6)*.35,0,1)[...,None]
    o=hx('#4a2606')*m(.985); o=o*(1-m(.96))+(hx('#d08a20')*(1-lt)+hx('#fff0b0')*lt)*m(.96); o=o*(1-m(.86))+hx('#3a1a06')*m(.86); o=o*(1-m(.83))+b*m(.83); return png(np.dstack([o/np.maximum(m(.985),1e-3),m(.985)])).resize((out,out),Image.LANCZOS)
def cut(src,n,out=420):
    im=sticker(Image.open(f'{src}/{n}.png'),.9,11,out=W); im=im.crop(im.getbbox()); im.thumbnail((out,out),Image.LANCZOS); return im
if __name__=='__main__':
    s,o=sys.argv[1:3]; sv=lambda im,f:im.save(f'{o}/{f}.webp',quality=90,method=6)
    for n in sys.argv[3:] or list(HERO)+list(BOSS)+['fallen','win','lantern']:
        if n in HERO: f,b=weapon(s,n); sv(f,'weapon_'+n.lower()); sv(b,'burst_'+n.lower())
        elif n in BOSS: sv(boss(s,n),'boss_'+n)
        elif n=='lantern': im=Image.open(f'{s}/{n}.png').convert('RGBA'); im=im.crop(im.getbbox()); im.thumbnail((300,300),Image.LANCZOS); sv(im,n)
        else: sv(cut(s,n),'foxy_'+n)
        print('OK',n,flush=True)
