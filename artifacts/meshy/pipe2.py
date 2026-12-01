import json,os,sys,time,urllib.request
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
M={
 'hero_nu':dict(
  prompt="Full body young female Chinese xianxia cultivator heroine, game character, beautiful face, long dark purple hair with twin buns decorated with pink flowers, layered pink hanfu robe over white inner robe with gold sash belt, wide flowing sleeves, long silk ribbon shawl, bead necklace, cloth shoes, holding nothing, standing in A-pose, clean separated arms and legs, high detail, realistic proportions",
  tex="pink silk hanfu outer robe with gold embroidered trim, white inner robe, gold sash belt, dark purple glossy hair with pink flower ornaments, light warm skin, pale pink translucent silk ribbon shawl, white bead necklace, pink cloth shoes",
  pose='a-pose', rig={"animation_type":"biped","height_meters":1.65}, acts=[0,30,14,129,178,8]),
 'linhho':dict(
  prompt="Mystical three-tailed spirit fox, Chinese mythological fox with sleek turquoise blue-green fur, white chest and belly, three large fluffy flowing tails, small crystal horn on forehead, pointed ears, glowing cyan eyes, slender legs, standing on four legs in neutral pose, game creature, high detail, realistic",
  tex="turquoise teal fur with soft gradients, white fluffy chest and tail tips, translucent cyan crystal horn, glowing cyan eyes, black nose, dark paws",
  rig={"animation_type":"quadruped"}, acts=[1155,1174,1152,1196]),
 'viemlang':dict(
  prompt="Fire wolf, large black-furred wolf with a burning mane of flames along its neck and back, glowing ember cracks on its fur, fiery orange eyes, sharp fangs, bushy tail with flame tip, muscular legs, standing on four legs in neutral pose, game creature, high detail, realistic",
  tex="charcoal black fur, glowing orange and red lava ember cracks, bright orange yellow flame mane and flame tail tip, glowing orange eyes, white fangs, dark grey claws",
  rig={"animation_type":"quadruped"}, acts=[1155,1174,1152,1196]),
 'thanhloc':dict(
  prompt="Jade spirit deer, elegant Chinese mythological stag with jade green fur and white spots, large branching antlers covered in glowing pink cherry blossom flowers, white chest, slender legs with dark hooves, gentle eyes, standing on four legs in neutral pose, game creature, high detail, realistic",
  tex="jade green fur with white spots, cream white chest and belly, light brown antlers covered in glowing pink cherry blossom flowers, dark brown hooves, gentle black eyes",
  rig={"animation_type":"quadruped"}, acts=[1155,1174,1152,1196]),
 'linhho3':dict(
  prompt="Three-tailed spirit fox standing on all four paws, horizontal quadruped body like a real fox, three separate long fluffy tails flowing backward behind its hips, sleek turquoise blue-green fur, white chest, small crystal horn on forehead, pointed ears, glowing cyan eyes, slender legs, standing on four legs in neutral side pose, game creature, high detail, realistic",
  tex="turquoise teal fur with soft gradients, three fluffy turquoise tails with white tips, white fluffy chest, translucent cyan crystal horn, glowing cyan eyes, black nose, dark paws",
  rig={"animation_type":"quadruped"}, acts=[1155,1174,1196]),
}
t=json.load(open('tasks.json'))
def save(): json.dump(t,open('tasks.json','w'),indent=1)
stage=sys.argv[1]
ks=[k for k in M if len(sys.argv)<3 or k in sys.argv[2:]]
if stage=='preview':
    for k in ks:
        c=M[k]; t.setdefault(k,{})
        if 'preview' in t[k]: continue
        b=dict(mode='preview',prompt=c['prompt'],ai_model='meshy-7.1',should_remesh=True,target_formats=['glb'],target_polycount=30000,topology='triangle')
        if c.get('pose'): b['pose_mode']=c['pose']
        t[k]['preview']=req('/openapi/v2/text-to-3d',b)['result']; save()
    for k in ks:
        d=wait('/openapi/v2/text-to-3d/'+t[k]['preview'])
        if d['status']=='SUCCEEDED': urllib.request.urlretrieve(d['thumbnail_url'],f'prev_{k}.png')
if stage=='rest':
    for k in ks:
        if 'refine' not in t[k]:
            t[k]['refine']=req('/openapi/v2/text-to-3d',dict(mode='refine',preview_task_id=t[k]['preview'],enable_pbr=True,target_formats=['glb'],texture_prompt=M[k]['tex'],texture_resolution='2k'))['result']; save()
    for k in ks:
        d=wait('/openapi/v2/text-to-3d/'+t[k]['refine'])
        if d['status']!='SUCCEEDED': continue
        urllib.request.urlretrieve(d['model_urls']['glb'],f'{k}_tex.glb'); urllib.request.urlretrieve(d['thumbnail_url'],f'tex_{k}.png')
        if 'rig' not in t[k]:
            t[k]['rig']=req('/openapi/v1/rigging',dict(input_task_id=t[k]['refine'],**M[k]['rig']))['result']; save()
    for k in ks:
        if 'rig' not in t[k]: continue
        d=wait('/openapi/v1/rigging/'+t[k]['rig'])
        if d['status']!='SUCCEEDED': continue
        urllib.request.urlretrieve(d['result']['rigged_character_glb_url'],f'{k}_rig.glb')
        if 'anim' not in t[k]:
            t[k]['anim']=req('/openapi/v1/animations',{"rig_task_id":t[k]['rig'],"action_ids":M[k]['acts']})['result']; save()
    for k in ks:
        if 'anim' not in t[k]: continue
        d=wait('/openapi/v1/animations/'+t[k]['anim'])
        r=d.get('result') or {}
        u=r.get('animation_glb_url') or next((v for kk,v in r.items() if 'glb' in kk and isinstance(v,str)),None)
        if u: urllib.request.urlretrieve(u,f'{k}_anim.glb')
print(req('/openapi/v1/balance'))
