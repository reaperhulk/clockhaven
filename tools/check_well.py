"""Recover gear phase from the turquoise indices in the rendered inspection footage."""
import base64
import io
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image
root=Path(sys.argv[1])
trace=np.loadtxt(root/'hubs.csv',delimiter=',')
if not np.all(np.isfinite(trace)) or not np.array_equal(trace[:,0],np.arange(len(trace))):
    sys.exit('Invalid or missing frame data')
catalog={}
for n,region,p,shaft,cx,cy,xx,xy,zx,zy in trace:
    if p>(.075 if region!=3 else .12): continue
    filename=root/f'{int(n):04d}.jpg'
    if not filename.exists(): sys.exit(f"Missing frame {n}")
    region=int(region)
    name=['','Sunwheel','Starwatch','Tideforge','Cloudspire'][region]
    with Image.open(filename) as image:
        if image.size!=(1280,800): sys.exit("Capture at 1280 × 800")
        buf=io.BytesIO()
        image.resize((800,500),Image.Resampling.LANCZOS).save(buf,format='JPEG',quality=88)
        rgb=np.asarray(image.crop((320,80,960,720)),dtype=np.int16)
    # Exclude the teal floor seen through the Tideforge spokes.
    y,x=np.where((rgb[:,:,1]-rgb[:,:,0]>55)&(rgb[:,:,2]-rgb[:,:,0]>45)&(rgb[:,:,1]>190))
    mat=np.array([[xx,zx],[xy,zy]])
    # Orthographic projection of vertical distance in screen pixels.
    rise=np.sqrt(max(0,xx*xx+zx*zx-xy*xy-zy*zy))
    samples=[]
    for i in range(4):
        a=2*np.pi*(i-1)/3
        pitch=.264 if i else .704
        lift=(pitch*.21*1.13-.07392)*rise
        center=np.array([cx,cy-lift])
        if i: center+=mat@(.968*np.array([np.sin(a),np.cos(a)]))
        u,v=np.linalg.inv(mat)@np.array([x+320.5-center[0],y+80.5-center[1]])
        lo,hi=(.122,.18) if i else (.43,.59)
        valid=(np.hypot(u,v)>lo)&(np.hypot(u,v)<hi)
        # Independent prediction from the drive shaft and tooth counts.
        phase=a+np.pi-(np.pi-a*32)/12 if i else 0
        expected=shaft*32/12+phase if i else -shaft
        if valid.sum()<9:
            print('missing',name,n,i)
            samples.append(None)
            continue
        pos=np.array([u[valid].mean(),v[valid].mean()])
        measured=np.arctan2(*pos)
        error=np.angle(np.exp(1j*(measured-expected)))
        target=center+mat@(np.linalg.norm(pos)*np.array([np.sin(expected),np.cos(expected)]))
        actual=center+mat@pos
        samples.append(np.round([*target,*actual,np.degrees(error),np.degrees(expected)],4).tolist())
    catalog.setdefault(name,[]).append([int(n),round(p*100,2),samples,base64.b64encode(buf.getvalue()).decode()])
if len(catalog)!=4: sys.exit('Missing districts')
for k,items in catalog.items():
    errors=[abs(m[4]) for item in items for m in item[2] if m]
    if not errors: sys.exit("No indices detected")
    print(k,len(items),len(errors),'median',round(np.median(errors),3),'peak',max(errors))
    if len(errors)!=4*len(items) or len(items)<15 or max(errors)>1.5:
        sys.exit("Pinion phase or enamel tracking failed")
    data=np.array([row[2] for row in items])
    measured=np.degrees(np.unwrap(np.radians(data[:,:,4]+data[:,:,5]),axis=0))
    expected=data[:,:,5]
    dt=1/(6 if k=='Tideforge' else 12)
    def slopes(angle):
        # Fit seven successive samples to suppress pixel jitter in small indices.
        windows=np.lib.stride_tricks.sliding_window_view(angle,7,axis=0)
        t=np.arange(7)-3
        return windows@t/(dt*(t@t))
    actual=slopes(measured)
    ideal=slopes(expected)
    # Compare how the train slows as load comes on. Differencing single
    # frames amplifies noise, so compare the first and last fitted speeds.
    speed_error=np.max(np.abs(actual-ideal))
    change=actual[-1]-actual[0]
    predicted=ideal[-1]-ideal[0]
    print(k,'peak speed error',round(speed_error,3),'deg/s, speed change',change.round(2),'expected',predicted.round(2))
    if speed_error>3 or np.max(np.abs(change-predicted))>3 or np.any(change*predicted<=0):
        sys.exit("Rendered gear speed or load response failed")
    for i,item in enumerate(items):
        window=min(max(i-3,0),len(actual)-1)
        item.append([window+1,*actual[window].round(3).tolist(),*ideal[window].round(3).tolist()])
    motion=measured-measured.mean(axis=0)
    ratio=np.linalg.lstsq(motion[:,0,None],motion[:,1:],rcond=None)[0][0]
    if np.ptp(measured[:,0])<60 or np.max(np.abs(ratio+32/12))>.03:
        sys.exit("Incorrect drive ratio")
    print(k, 'measured pinion ratios', np.round(ratio,4))
(root/'inspection.html').write_text(Path(__file__).with_name('well_inspection.html').read_text().replace('__DATA__',json.dumps(catalog)))
