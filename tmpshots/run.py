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
dev={'big':make(['iPhone 17','iPhone 16','iPhone 18']),'small':make(['iPhone SE (3rd generation)','iPhone 13 mini','iPhone 12 mini','iPhone 17e','iPhone 16e'])}; print(dev,flush=True)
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

run('big','dark',U+'testShort'); run('big','light',U+'testNames')
o=open(sh('xcrun','simctl','get_app_container',dev['big'],'com.glabs.Flagify','data').stdout.strip()+'/tmp/perf.txt').read()
for k in ('land','names'):
    v=sorted((float(a),float(z)) for a,z in re.findall(r'COUNT '+k+r' ([\d.]+) ([\d.]+)',o))
    if v: print('PERF',k,len(v),'median',v[len(v)//2],'p95',v[int(len(v)*.95)],'max',v[-1])
run('big','light',U+'testClip',video=True)
run('small','light',U+'testShort',U+'testSummary')
run('big','light',U+'testTour')
o=open(sh('xcrun','simctl','get_app_container',dev['big'],'com.glabs.Flagify','data').stdout.strip()+'/tmp/perf.txt').read()
for k in ('land','names'):
    v=sorted((float(a),float(z)) for a,z in re.findall(r'COUNT '+k+r' ([\d.]+) ([\d.]+)',o))
    if v: print('PERF',k,len(v),'median',v[len(v)//2],'p95',v[int(len(v)*.95)],'max',v[-1])
