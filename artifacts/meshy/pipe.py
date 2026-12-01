import json,os,time,urllib.request
K=os.environ['MESHY_API_KEY']
H={'Authorization':'Bearer '+K,'Content-Type':'application/json'}
def req(path,body=None):
    r=urllib.request.Request('https://api.meshy.ai'+path,data=json.dumps(body).encode() if body else None,headers=H)
    return json.load(urllib.request.urlopen(r))
def wait(path):
    while True:
        d=req(path)
        if d['status'] in('SUCCEEDED','FAILED','CANCELED'):
            print(path,d['status'],d.get('consumed_credits'),d.get('task_error'),flush=True); return d
        time.sleep(10)
t=json.load(open('tasks.json'))
cfg={'hero_nam':{'rig':{"animation_type":"biped","height_meters":1.75},'acts':[0,30,14,129,125,178,8,33]},
     'hoakylan':{'rig':{"animation_type":"quadruped"},'acts':[1155,1174,1152,1196,1194,1180]}}
for k,c in cfg.items():
    d=wait('/openapi/v2/text-to-3d/'+t[k]['refine'])
    urllib.request.urlretrieve(d['model_urls']['glb'],f'{k}_tex.glb'); urllib.request.urlretrieve(d['thumbnail_url'],f'tex_{k}.png')
    if 'rig' not in t[k]:
        t[k]['rig']=req('/openapi/v1/rigging',dict(input_task_id=t[k]['refine'],**c['rig']))['result']; json.dump(t,open('tasks.json','w'),indent=1)
for k,c in cfg.items():
    d=wait('/openapi/v1/rigging/'+t[k]['rig'])
    if d['status']!='SUCCEEDED': continue
    urllib.request.urlretrieve(d['result']['rigged_character_glb_url'],f'{k}_rig.glb')
    if 'anim' not in t[k]:
        t[k]['anim']=req('/openapi/v1/animations',{"rig_task_id":t[k]['rig'],"action_ids":c['acts']})['result']; json.dump(t,open('tasks.json','w'),indent=1)
for k in cfg:
    if 'anim' not in t[k]: continue
    d=wait('/openapi/v1/animations/'+t[k]['anim'])
    print(json.dumps(d.get('result'))[:600])
    r=d.get('result') or {}
    u=r.get('animation_glb_url') or next((v for kk,v in r.items() if 'glb' in kk and isinstance(v,str)),None)
    if u: urllib.request.urlretrieve(u,f'{k}_anim.glb')
print(req('/openapi/v1/balance'))
