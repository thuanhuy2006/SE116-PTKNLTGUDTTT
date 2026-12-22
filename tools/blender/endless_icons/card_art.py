"""Tranh thẻ chọn Vũ khí và tranh Foxy (gục ngã / tổng kết) chế độ Vô Tận: ghép ảnh model thật (tools/build_endless_card_shots.gd)
lên nền khói, thêm hiệu ứng, phủ nét cọ như tranh trang bị (paint.py). Mép tan dần vào lòng khung thẻ.
python card_art.py <thư mục ảnh model> <thư mục ra>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from paint import *
Q=640
def fit(a): return np.asarray(Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).resize((Q,Q),Image.BICUBIC))/255.
def lay(src,n,cx,cy,s,flip=False,rot=0):
    """ảnh model đặt tâm (cx,cy) phóng s (theo bề ngang tranh) → (màu, alpha)"""
    im=Image.open(f'{src}/{n}.png').convert('RGBA'); im=im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im
    im=im.rotate(rot,Image.BICUBIC,expand=False).resize((round(Q*s),)*2,Image.LANCZOS); o=Image.new('RGBA',(Q,Q),(0,0,0,0)); o.paste(im,(round(cx*Q-im.width/2),round(cy*Q-im.height/2))); a=np.asarray(o)/255.; return a[...,:3],a[...,3:]
def grade(c,lo,hi,k):
    """nhuộm vật ở xa về màu vùng đất"""
    g=(c@np.array([.3,.59,.11]))[...,None]; t=hx(lo)*(1-g)+hx(hi)*g; return c*(1-k)+t*k
def rimlight(al,dx,dy,w=5):
    return np.clip(al-np.roll(ni.gaussian_filter(al,(w,w,0)),(dy,dx),(0,1)),0,1)*al
# vũ khí → nền (góc tối, khói, quầng), Boss (ảnh, tâm, cỡ, lật), màu nhuộm Boss, Foxy (ảnh, tâm, cỡ, lật), hiệu ứng, màu viền
CARD={
 'Sword':(('#04100a','#14442a','#4ac070'),('Elder',.5,.29,1.16,False),('#04140c','#a8e088',.42),('Sword',.52,.76,.74,False),lambda:swoosh(((40,430,300,330,.35),(20,250,150,400,.25)),(200,255,190),5)+motes(34,3,(170,255,150),0,512,2.4),'#a0ffa0'),
 'Fan':(('#120b04','#54381a','#f0b048'),('Pharaoh',.52,.36,1.12,False),('#1c1006','#ffd890',.34),('Fan',.5,.76,.72,True),lambda:swoosh(((10,470,260,360,.3),(270,470,505,330,.25),(60,300,200,220,-.3)),(255,240,190),5)+motes(40,5,(255,215,120),0,512,2.4),'#ffe090'),
 'Gun':(('#030c10','#0e3c44','#30b0a0'),('Mire',.52,.35,1.1,False),('#031014','#90f0d8',.36),('Gun',.46,.77,.74,False),lambda:sparks(330,352,46,-10,60,90,8,((255,255,230),(255,220,120),(240,140,40)),10)+motes(30,7,(140,255,220),0,512,2.4),'#80ffe0'),
 'Hammer':(('#100502','#6a2c08','#ffb040'),('Dragon',.56,.27,1.12,False),('#180403','#ffb070',0),('Hammer',.54,.78,.78,False),lambda:sparks(130,440,60,20,160,170,9)+motes(50,9,(255,170,70),0,512,2.8),'#ffb060')}
SEED={'Sword':21,'Fan':33,'Gun':45,'Hammer':57}
def smooth(m): return m*m*(3-2*m)
def ink(im,k=.7):
    bl=ni.gaussian_filter(im,(2.5,2.5,0)); im=np.clip(im+(im-bl)*k,0,1); return im*im*(3-2*im)*.4+im*.6
def card(src,n):
    """→ (lớp sau: Boss trên nền khói, mép tan dần · lớp trước: Foxy kèm bóng, chân tan dần)"""
    b,bs,gr,fx_,fx,rm=CARD[n]; bk=fit(np.clip(bg(*b,.5,.4,SEED[n],1.2),0,1)); y,x=np.mgrid[0:Q,0:Q]/Q
    c,a=lay(src,*bs[:4],flip=bs[4]); a=a*smooth(np.clip((.84-y)/.22,0,1))[...,None]
    c=grade(c,*gr)*1.02; c=c*(1-.6*np.clip((y-.45)/.4,0,1))[...,None]            # chân Boss chìm vào tối để Foxy nổi lên
    gl=ni.gaussian_filter(a,(26,26,0)); im=screen(bk,gl*hx(b[2])*.55); im=im*(1-a)+c*a; im=screen(im,rimlight(a,-7,8)*hx(rm)*.55)
    im=ink(kuwa(np.clip(im,0,1),3)); m=smooth(np.clip((.5-np.abs(x-.5))/.13,0,1)*np.clip(y/.12,0,1)*np.clip((1-y)/.2,0,1))
    back=Image.fromarray((np.dstack([im,m])*255).astype('uint8'))
    f,fa=lay(src,*fx_[:4],flip=fx_[4]); f=ink(kuwa(np.clip(screen(f*1.05,rimlight(fa,8,9)*hx(rm)*.8),0,1),2)); sh=np.clip(ni.gaussian_filter(np.roll(fa,12,0),(16,16,0))*.75+ni.gaussian_filter(fa,(3,3,0))*.6,0,1)
    A=fa+sh*(1-fa); rgb=f*fa/np.maximum(A,1e-4); e=fit(np.clip(bloom(fx(),.8),0,1)); g=e.max(-1,keepdims=True); A2=np.maximum(A,g); rgb=np.clip((screen(rgb*A,e))/np.maximum(A2,1e-4),0,1)
    A2=A2*smooth(np.clip((.985-y)/.16,0,1)*np.clip((.5-np.abs(x-.5))/.03,0,1))[...,None]
    return back,Image.fromarray((np.dstack([rgb,A2])*255).astype('uint8'))
def cut(src,n,box=None,out=420):
    """Foxy tách nền, viền trắng kiểu nhãn dán để nổi trên giấy"""
    im=Image.open(f'{src}/{n}.png').convert('RGBA'); a=np.asarray(im)/255.; al=a[...,3:]; c=kuwa(a[...,:3],2); w=np.clip(ni.gaussian_filter(ni.grey_dilation(al,(13,13,1)),(1.2,1.2,0)),0,1); s=np.clip(ni.gaussian_filter(np.roll(w,8,0),(9,9,0)),0,1)*.45
    rgb=np.array([1,.97,.88])*(1-al)+c*1.04*al; A=w+s*(1-w); rgb=(rgb*w+np.array([.2,.1,.04])*s*(1-w))/np.maximum(A,1e-4)
    o=Image.fromarray((np.clip(np.dstack([rgb,A]),0,1)*255).astype('uint8')); o=o.crop(o.getbbox()); o.thumbnail((out,out),Image.LANCZOS); return o
if __name__=='__main__':
    s,o=sys.argv[1:3]; sv=lambda im,f:im.save(f'{o}/{f}.webp',quality=90,method=6)
    for n in sys.argv[3:] or list(CARD)+['fallen','win','greedy_treasure','lantern']:
        if n in CARD: b,f=card(s,n); sv(b,'card_'+n.lower()); sv(f,'hero_'+n.lower())
        elif n=='lantern': im=Image.open(f'{s}/{n}.png').convert('RGBA'); im=im.crop(im.getbbox()); im.thumbnail((300,300),Image.LANCZOS); sv(im,n)
        else: sv(cut(s,n),{'fallen':'foxy_fallen','win':'foxy_win'}.get(n,'chest'))
        print('OK',n,flush=True)
