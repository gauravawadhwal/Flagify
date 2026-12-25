import json,subprocess as sp,re,base64,os,signal,time
def sh(*a,**k): return sp.run(a,capture_output=True,text=True,**k)
rts=[r for r in json.loads(sh('xcrun','simctl','list','runtimes','-j').stdout)['runtimes'] if r['isAvailable'] and 'iOS' in r['name']]
rts.sort(key=lambda r:[int(x) for x in r['version'].split('.')])
rt=rts[-1]; print('runtime',rt['name'])
types=json.loads(sh('xcrun','simctl','list','devicetypes','-j').stdout)['devicetypes']
print([t['name'] for t in types if 'iPhone' in t['name']])
def make(names):
    ids={t['name']:t['identifier'] for t in types}
    rest=[t['name'] for t in types if 'iPhone' in t['name']][::-1]
    for n in names+rest:
        if n in ids:
            r=sh('xcrun','simctl','create','shots '+n,ids[n],rt['identifier'])
            if r.returncode==0 and r.stdout.strip(): print('using',n); return r.stdout.strip()
            print(n,r.stderr.strip()[:200])
    raise SystemExit('no iPhone')
dev={'big':make(['iPhone 17','iPhone 16','iPhone 18'])}; print(dev,flush=True)
XB=['-project','Flagify.xcodeproj','-scheme','Flagify','-derivedDataPath','dd','CODE_SIGNING_ALLOWED=NO']
r=sh('xcodebuild','build-for-testing',*XB,'-destination','id='+dev['big'])
for l in sorted(set(re.findall(r'.*(?:error|swift.*warning):.*',r.stdout+r.stderr))): print(l)
print('build',r.returncode,flush=True)
if r.returncode: raise SystemExit(1)
def b64(f,n):
    b=base64.b64encode(open(f,'rb').read()).decode()
    for i in range(0,len(b),20000): print(f'IMG|{n}|'+b[i:i+20000])
def emit(f,n):
    sp.run(['sips','-Z','1500','-s','format','jpeg','-s','formatOptions','75',f,'--out','o.jpg'],stdout=sp.DEVNULL,check=True); b64('o.jpg',n)
def run(size,look,*only,video=False):
    u=dev[size]; id=f'{size}-{look}-'+only[0].split('/')[-1]
    sh('xcrun','simctl','boot',u); sh('xcrun','simctl','bootstatus',u,'-b'); sh('xcrun','simctl','ui',u,'appearance',look)
    if video: v=sp.Popen(['xcrun','simctl','io',u,'recordVideo','--codec','h264','--force','v.mov'],stderr=sp.DEVNULL)
    res=os.path.abspath(id+'.xcresult')
    r=sh('xcodebuild','test-without-building',*XB,'-destination','id='+u,'-resultBundlePath',res,*['-only-testing:'+o for o in only])
    for l in (r.stdout+r.stderr).splitlines():
        if re.search(r'error:|Test Case.*(failed|passed)|Executed|\*\*',l): print(id,l)
    if r.returncode: print('TAIL',*[l[:300] for l in (r.stdout+r.stderr).splitlines()[-40:]],sep='\n  ')
    if video:
        v.send_signal(signal.SIGINT); v.wait()
        if sh('avconvert','--source','v.mov','--preset','Preset1280x720','--output','v.mp4','--replace').returncode: os.rename('v.mov','v.mp4')
        b64('v.mp4','clip')
    sh('xcrun','xcresulttool','export','attachments','--path',res,'--output-path','x-'+id)
    m=f'x-{id}/manifest.json'
    if os.path.exists(m):
        for c in json.load(open(m)):
            for a in c['attachments']:
                f=f"x-{id}/"+a['exportedFileName']
                if f.endswith('.png'): emit(f,f'{size}-{look}-'+re.sub(r'_\d+_[0-9A-Fa-f-]{36}\.png$','',a['suggestedHumanReadableName']).replace(' ',''))
    print(id,'done',flush=True)
U='FlagifyUITests/Atlas/'

import threading
def watch():
    n=0
    while True:
        time.sleep(4)
        r=sh('ps','-Ao','pid,pcpu,etime,comm')
        for l in r.stdout.splitlines():
            if l.rstrip().endswith('Flagify.app/Flagify'):
                p=l.split(); print('CPU',time.strftime('%H:%M:%S'),*p[:3],flush=True)
                if float(p[1])>85 and n<6:
                    n+=1; sh('sample',p[0],'2','-file','s.txt')
                    t=open('s.txt').read() if os.path.exists('s.txt') else ''
                    i=t.find('Call graph'); print('SAMPLE',n); print('\n'.join(x[:230] for x in t[i:].splitlines()[:110]),flush=True)
threading.Thread(target=watch,daemon=True).start()
for t in ('testBrazil','testGuiana','testRest','testAmerica'): run('big','light',U+t)
dev['small']=make(['iPhone SE (3rd generation)','iPhone 13 mini','iPhone 12 mini','iPhone 16e']); run('small','dark',U+'testSmall')
