"""Pre-filter three studio strip lights and a skylight into an octahedral map."""
import numpy as np
from PIL import Image

size = 256
axis = (np.arange(size)+.5)*2/size-1
x, y = np.meshgrid(axis,axis)
z = 1-np.abs(x)-np.abs(y)
x += np.sign(x)*np.minimum(z,0)
y += np.sign(y)*np.minimum(z,0)
ray = np.stack((x,y,z),axis=-1)
ray /= np.linalg.norm(ray,axis=-1,keepdims=True)
light = np.zeros_like(ray)


def panel(center, width, height, tint):
    direction = np.array(center)/np.linalg.norm(center)
    across = np.cross(direction,[0,1,0])
    across /= np.linalg.norm(across)
    up = np.cross(across,direction)
    angle = np.maximum(.01,ray@direction)
    u = np.maximum(0,np.abs(ray@across)/angle-width)
    v = np.maximum(0,np.abs(ray@up)/angle-height)
    # Integrated edge softness for burnished brass.
    light[:] += np.exp(-18*(u*u+v*v))[...,None]*tint


panel([-.48,.85,-.19],.55,.065,[1,.84,.57])
panel([.32,.42,-.87],.085,.88,[.55,.81,1])
panel([-.9,-.09,.55],.045,.68,[1,.48,.15])
panel([.83,.16,.39],.32,.02,[.23,.61,.89])
Image.fromarray(np.uint8(np.clip(light,0,1)*255+.5)).save("studio.png")

# Local irradiance on the engraved top plate. Each fixed lamp's foot
# blocks part of the light. The inlaid rosettes fit the four lamp bases.
axis = (np.arange(1024)+.5)*10.24/1024-5.12
x, z = np.meshgrid(axis,axis)
dx = abs(x)-1.18
dz = abs(z-1.375)-.875
d = np.hypot(dx,dz)
a = np.arctan2(dx,dz)
pool = np.exp(-3.4*d*d)*np.clip((d-.055)*6,0,1)
shade = np.clip(1.2*np.exp(-13*d)+.44*np.exp(-((d-.18)/.05)**2),0,1)
engraving = np.minimum(abs(d-.18),abs(d-.41))
engraving = np.minimum(engraving,abs(d-.32-.055*np.cos(a*8)))
inlay = np.clip((.014-engraving)*100,0,1)
Image.fromarray(np.uint8(np.stack([pool,shade,inlay],axis=-1)*255+.5)).save("lamps.png")
