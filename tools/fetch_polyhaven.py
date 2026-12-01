"""Download CC0 textures/HDRIs from Poly Haven (https://polyhaven.com, CC0) into game/assets/tex."""
import json, os, sys, urllib.request
OUT = os.path.join(os.path.dirname(__file__), '..', 'game', 'assets', 'tex')
TEX = ['aerial_grass_rock', 'forrest_ground_01', 'brown_mud_leaves_01', 'rocky_terrain_02', 'cobblestone_floor_08',
       'aerial_rocks_02', 'rock_face', 'bark_brown_02', 'wood_planks', 'roof_tiles', 'plastered_wall_02', 'dry_ground_rocks', 'mud_cracked_dry_riverbed_002']
MAPS = {'Diffuse': 'diff', 'nor_gl': 'nor', 'arm': 'arm'}
HDRI = ['kloofendal_48d_partly_cloudy_puresky']
def get(u, p):
    if os.path.exists(p): return
    urllib.request.urlretrieve(u, p); print('ok', p)
os.makedirs(OUT, exist_ok=True)
for t in TEX:
    try:
        d = json.load(urllib.request.urlopen('https://api.polyhaven.com/files/' + t))
        for k, s in MAPS.items():
            get(d[k]['1k']['jpg']['url'], os.path.join(OUT, f'{t}_{s}.jpg'))
    except Exception as e: print('fail', t, e)
for h in HDRI:
    d = json.load(urllib.request.urlopen('https://api.polyhaven.com/files/' + h))
    get(d['hdri']['2k']['hdr']['url'], os.path.join(OUT, h + '_2k.hdr'))
