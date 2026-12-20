"""Pre-filter three studio strip lights and a skylight into an octahedral map."""
import numpy as np
from PIL import Image

# Equal-area sampling keeps illumination independent of the distortion
# of the octahedral lookup. Each sample represents the same solid angle.
i = np.arange(16384) + .5
z = 1 - 2*i/i.size
phi = np.pi*(3-np.sqrt(5))*i
r = np.sqrt(1-z*z)
ray = np.column_stack((r*np.cos(phi), r*np.sin(phi), z))
# Cool sky above the workshop, dim warm return from the brass deck.
above = np.clip(.5 + .65*ray[:, 1:2], 0, 1)
light = above*[.31, .34, .40] + (1-above)*[.12, .07, .035]


def panel(center, width, height, tint):
    direction = np.array(center)/np.linalg.norm(center)
    across = np.cross(direction,[0,1,0])
    across /= np.linalg.norm(across)
    up = np.cross(across,direction)
    facing = ray@direction
    angle = np.maximum(.01, facing)
    u = np.maximum(0,np.abs(ray@across)/angle-width)
    v = np.maximum(0,np.abs(ray@up)/angle-height)
    light[:] += ((facing > 0)*np.exp(-75*(u*u+v*v)))[:, None]*tint


panel([-.48,.85,-.31],.68,.09,[1,.84,.57])
panel([.32,.42,-.87],.085,.88,[.55,.81,1])
panel([-.9,-.09,.55],.045,.68,[1,.48,.15])
panel([.83,.16,.39],.32,.02,[.23,.61,.89])

# Store both edges of the octahedron at texel centers. The mirrored
# endpoints agree even when a reflection crosses the rear hemisphere.
size = 128
x, y = np.meshgrid(*[np.linspace(-1, 1, size)]*2)
z = 1-np.abs(x)-np.abs(y)
x += np.sign(x)*np.minimum(z, 0)
y += np.sign(y)*np.minimum(z, 0)
axes = np.stack((x, y, z), axis=-1).reshape(-1, 3)
axes /= np.linalg.norm(axes, axis=-1, keepdims=True)


def prefilter(roughness):
    # GGX reflection probe approximation with view = normal. The
    # half-angle identity gives (N.H)^2 = (1 + N.L)/2. Constant factors
    # cancel when normalizing each weighted average.
    result = []
    for block in np.split(axes, 64):
        cosine = block @ ray.T
        weight = np.maximum(cosine, 0) / (1 + .5*(1+cosine)*(roughness**4-1))**2
        result.append((weight @ light) / weight.sum(axis=1, keepdims=True))
    return np.vstack(result).reshape(size, size, 3)


polished, worn = prefilter(.25), prefilter(.55)
# Keep the panel cores below saturation in the 8-bit linear atlas.
atlas = .74*np.vstack((polished, worn))
assert atlas.max() < 1
Image.fromarray(np.uint8(np.clip(atlas, 0, 1)*255+.5)).save("studio.png")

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
