"""Bake the fixed city's hemispherical visibility and soft key shadow."""
import math
from pathlib import Path
import struct
import subprocess
import tempfile

import numpy as np
from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene


def geometry(path):
    points, normals, triangles = [], [], []
    offset = 0
    with path.open("rb") as stream:
        while header := stream.read(8):
            count, indices = struct.unpack("<II", header)
            points.append(np.fromfile(stream, "<f4", 3*count).reshape(-1, 3))
            normals.append(np.fromfile(stream, "<f4", 3*count).reshape(-1, 3))
            triangles.append(np.fromfile(stream, "<i4", indices).reshape(-1, 3) + offset)
            offset += count
    return map(np.concatenate, (points, normals, triangles))


def visibility(scene, p, n):
    # Fixed world-space Fibonacci directions give coincident vertices the
    # same samples. Fade distant blockers to keep the city legible.
    origin = p + n*.009
    weight = np.zeros(len(p), np.float32)
    blocked = np.zeros_like(weight)
    for i in range(32):
        y = (i+.5)/32
        azimuth = i*2.39996323
        r = math.sqrt(1-y*y)
        d = np.array([r*math.sin(azimuth), y, r*math.cos(azimuth)], np.float32)
        cosine = np.maximum(0, (n*d).sum(axis=1))
        front = cosine > 0
        rays = np.broadcast_to(d,(front.sum(),3)).copy()
        hit = scene.run(origin[front], rays, query="DISTANCE")
        weight += cosine
        blocked[front] += cosine[front]/(1+hit*1.8)
    sky = 1-blocked/np.maximum(weight, .5)
    # DirectionalLight3D basis.z at (-53, -38, 0). Sample a broad disk
    # to soften tower silhouettes on the streets below.
    sun = np.zeros_like(weight)
    for i in range(6):
        a = i*2.39996323
        r = .11*math.sqrt((i+.5)/6)
        d = np.array([-.3705+r*math.cos(a),.7986,.4742+r*math.sin(a)],np.float32)
        cosine = np.maximum(0, (n*d).sum(axis=1))
        rays = np.broadcast_to(d,p.shape).copy()
        hit = scene.run(origin,rays,query="DISTANCE")
        sun += cosine*(hit>8)/6
    return np.clip(.12+.56*sky+.32*sun,0,1)


def bake(path):
    p, n, faces = geometry(path)
    scene = EmbreeScene()
    mesh = TriangleMesh(scene, p, faces)
    values = np.concatenate([visibility(scene,p[i:i+65536],n[i:i+65536])
                             for i in range(0,len(p),65536)])
    assert np.isfinite(values).all() and np.ptp(values) > .4
    print("Sky visibility",np.percentile(values,[5,50,95]))
    np.rint(values*255).astype("u1").tofile(path)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)/"sky"
        for target in ["skyline", "streets"]:
            for mode in ["geometry", "apply"]:
                subprocess.run(["python3","tools/check_godot.py","--expect","PASS: sky",
                                "godot","--headless","--script","tools/sky_bake.gd",
                                "--",mode,str(path),target],check=True)
                if mode == "geometry":
                    bake(path)
