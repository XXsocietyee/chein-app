# 组长本机用的走法，云端照里面的网页脚本改成 playwright，不能直接跑（它靠本机的浏览器工具）
# webflow.py 页 输出目录 主题：真故事页上把连线从「到了」走到回故事，逐帧记位置，关键时刻截图
import subprocess,json,base64,sys,time,io,os
from PIL import Image
PG,out,look=sys.argv[1:4]; os.makedirs(out,exist_ok=True)
def orca(*a):
    r=subprocess.run(['orca',*a,'--page',PG,'--json'],capture_output=True,text=True,timeout=60); return json.loads(r.stdout)
def ev(x):
    r=orca('eval','--expression',x); r=r.get('result') or r; return r.get('result') if isinstance(r,dict) else r
def wait(x,t=90):
    e=time.time()+t
    while time.time()<e:
        v=ev(x)
        if v not in (None,'','0','走',0): return v
        time.sleep(.2)
    return '超时'
def shot(n):
    r=orca('screenshot','--format','png')['result']; b=r.get('data') or r.get('base64') or r.get('image')
    im=Image.open(io.BytesIO(base64.b64decode(b.split(',')[-1]))).convert('RGB'); k=im.width/float(ev('innerWidth'))
    im.crop((round(20*k),round(6*k),round((20+390*.88)*k),round((6+844*.88)*k))).save(f'{out}/{look}-{n}.png')
def go(js):
    ev("window.__s='走';V.until((async()=>{%s})().catch(e=>{window.__e=String(e&&e.stack||e)})).then(()=>V.show()).then(()=>window.__s='好');1"%js); return wait('window.__s')
PART=sys.argv[4] if len(sys.argv)>4 else 'abc'
if 'b' in PART and 'a' not in PART and str(ev('window.__st?1:0'))!='1': PART='a'+PART
if 'a' in PART:
    ev('location.reload();1'); time.sleep(1.5); wait("typeof RP!=='undefined'&&typeof DICE!=='undefined'&&document.readyState==='complete'?1:0")
    ev("const c=document.createElement('style');c.textContent='#ph{position:fixed!important;left:20px!important;top:6px!important;margin:0!important;transform-origin:0 0!important;transform:scale(.88)!important;z-index:99999!important}';document.head.append(c);1")
    ev(r"""window.zz=ms=>new Promise(r=>setTimeout(r,ms));window.up=(f,ms=20000)=>new Promise((r,j)=>{const t=performance.now(),k=()=>{let v=0;try{v=f()}catch(e){}v?r():performance.now()-t>ms?j(new Error('等不到 '+f)):setTimeout(k,40)};k()});
    window.LOG=[];const R=e=>{if(!e)return null;const q=JN.u.rect(e);return [q.x,q.y,q.w,q.h].map(v=>+v.toFixed(1))},op=e=>e?+(+getComputedStyle(e).opacity).toFixed(2):null;
    const tk=V.tick;window.__rec=0;V.tick=async dt=>{await tk(dt);if(!__rec)return;const rd=SCR.querySelector('.rd'),j=SCR.querySelector('.jn'),st=SCR.querySelector('.jn-st'),c=window.__i==null?null:SCR.querySelector('.nx[data-i="'+__i+'"]'),im=c&&c.querySelector('.jnim');
    LOG.push({t:Math.round(performance.now()-__t0),tag:__rec,sc:Math.round(rd.scrollTop*10)/10,rd:op(rd),last:st&&st.lastElementChild?R(st.lastElementChild):0,lv:st&&st.lastElementChild?st.lastElementChild.style.visibility:'',jn:!!j,q:j?R(j.querySelector('.jn-q')):0,qo:j?op(j.querySelector('.jn-q')):0,cv:!!(j&&j.querySelector('.jn-e')),o:j?R(j.querySelector('.jn-o')):0,oo:j?op(j.querySelector('.jn-o')):0,card:c&&c.style.display!=='none'?R(c):0,im:im?R(im):0,imo:im?op(im)+im.style.visibility:'',mark:c?R(c.querySelector('.ec-m')):0,hd:op(document.querySelector('.tophd__t')),m:j?j.querySelector('.jn-m').textContent:''})};V.go=1;1""")
    print(go("JN.snd=false;RP.set(0,'%s','PAL');const g=JN.start;window.__g=g;JN.start=()=>{};RP.q('match');await zz(4000);JN.start=g;const s=S.stops.find(x=>!x.done);window.__st=s;window.__i=s.i;const rd=SCR.querySelector('.rd');rd.scrollTop-=130;await zz(300)".replace("PAL","yellow" if look=="paper" else "default")%look), ev('window.__e||""'), ev('JSON.stringify([__i,__st.n._jn.k,!!JN.X()])')); shot('00-前')
    ev("window.__t0=performance.now();window.__rec='进';RUN.now=0;openStop(__st,null,true);1")
    for n,ms in (('01-点后0.2秒',200),('02-点后0.7秒',500)): go(f'await zz({ms})'); shot(n)
    print(go("await up(()=>JN.X())"),ev('window.__e||""'))
    for n,ms in (('03-开0秒',1),('04-开0.2秒',200),('05-开0.5秒',300),('06-开0.8秒',300)): go(f'await zz({ms})'); shot(n)
    print(go("await up(()=>JN.X().ph==='play');await zz(1500)"),ev('window.__e||""')); shot('07-可玩')
if 'b' in PART:
    ev("""window.__rec='玩';window.tapP=t=>[...SCR.querySelectorAll('.mk')].find(b=>b.textContent===t&&!b.disabled).click();
    window.pe=(k,x,y)=>{const X=20+x*.88,Y=6+y*.88,e=window.__el&&k!=='pointerdown'?window.__el:document.elementFromPoint(X,Y);window.__el=e;e.dispatchEvent(new PointerEvent(k,{bubbles:true,cancelable:true,composed:true,pointerId:1,pointerType:'touch',isPrimary:true,button:0,buttons:k==='pointerup'?0:1,clientX:X,clientY:Y}))};
    window.slide=async(x,y,u,v,ms)=>{const n=Math.round(ms/16);for(let i=1;i<=n;i++){pe('pointermove',x+(u-x)*i/n,y+(v-y)*i/n);await zz(16)}};1""")
    print(go("pe('pointerdown',280,429);await slide(280,429,300,520,350)"),ev('window.__e||""')); shot('07b-拖着')
    print(go("await slide(300,520,268,555,150);await slide(268,555,240,555,150);pe('pointerup',240,555);await zz(500)")); shot('07c-咬上0.5'); go('await zz(1500)'); shot('07d-对了一行')
    print(go("const o=__st.n._jn.o;tapP(o[0][1]);await zz(300);tapP(o[1][0]);await zz(340+750)"),ev('window.__e||""')); shot('08-错')
    print(go("await zz(700)")); shot('09-错话'); go("await zz(2600)"); shot('09b-接着玩')
if 'e' in PART:
    print(go("const o=__st.n._jn.o;for(const k of [0,1,3]){const p=o[k];tapP(p[1]);await zz(200);tapP(p[0]);await zz(1300)}await up(()=>JN.X().ph==='read');"),ev('window.__e||""')); shot('10-做完')
    go('await zz(1900)'); shot('11-回应')
if 'c' in PART:
    go("window.__rec='回';window.__t1=performance.now();SCR.querySelector('.jn-go').click();await zz(33)"); shot('12-回0.03')
    for n,ms in (('13-回0.1',67),('13-回0.2',100),('14-回0.3',100),('14-回0.4',100),('15-回0.6',200),('16-回0.8',200),('17-回1.2',400),('18-回3',1800)): go(f'await zz({ms})'); shot(n)
    ev('window.__rec=0;window.__dead=1'); L=ev('JSON.stringify(LOG)'); json.dump(json.loads(L),open(f'{out}/{look}.json','w'),ensure_ascii=False); print(look,len(json.loads(L)),'帧',ev('V.err.slice(0,3).join("/")'))
