"""Registry and review gate for tools/gallery.sh. Run from the project root."""
import json
import sys
from pathlib import Path
from gallery_media import ROOT, RAW

INDEX = Path('tools/explorer/effects.json')
def data(table):
    return json.loads(Path('data',table+'.json').read_text())

entries = {}
night = set()
def add(key, group, name, when, dark=False):
    assert key not in entries, key
    entries[key] = dict(id=key,name=name,group=group,when=when.rstrip('.')+'.')
    if dark:
        night.add(key)

shots = {
 'pistol':'Fire your starting pistol', 'smg':'Hold the trigger for a quick burst',
 'shotgun':'Fire eight pellets at once', 'rifle':'Shoot through a line of zombies',
 'ak':'Hold the trigger for steady rifle fire', 'minigun':'Keep the barrels spinning',
 'crossbow':'Fire an explosive bolt','raygun':'Shoot a glowing green ball',
 'goose':'Launch a goose into a crowd','voidstaff':'Fire a blast that jumps between targets',
 'blade':'Strike a zombie at close range','golden':'Fire the only round in the chamber',
 'seeker':'Hold to load rockets and release to send them after a target',
 'deagle':'Fire a heavy pistol round through two bodies','bigiron':'Fire a revolver round through three bodies',
 'p90':'Spray bullets from a fifty-round magazine','famas':'Fire a tight rifle burst',
 'm60':'Hold the trigger on a hundred-round belt','awp':'Fire a single high-powered shot',
 'inlaws':'Fire a barrel of twelve pellets','dualies':'Alternate shots between two pistols',
 'gust':'Blow zombies backwards','freezer':'Hold the ray on a zombie until it freezes','hole':'Pull a crowd into a hole',
 'bees':'Release bees that chase zombies','shrink':'Shrink zombies small enough to step on',
 'yeet':'Reload to throw the gun and blow up the rounds left inside',
 'shield':'Raise the lid and throw it like a boomerang','cards':'Play a card from your hand',
 'violet':'Spray purple fire that jumps between zombies'}
for key,when in shots.items():
    add('gun_'+key,'Weapons',data('weapons')[key]['name'],when,key not in ('cards','blade'))
for key in 'grenade raygun voidstaff goose yeet crossbow seeker'.split():
    name = 'Grenade' if key=='grenade' else data('weapons')[key]['name']
    add('boom_'+key,'Explosions',name,'A grenade goes off in a crowd' if key=='grenade' else f'The blast from {name} hits a crowd',True)
for key,name,when in [
    ('chain','Chain lightning','A bolt jumps from zombie to zombie'),
    ('bolt','Lightning strike','Lightning strikes from above and from your hand'),
    ('slam','Ground slam','A warning circle fills up and the ground bursts'),
    ('spit','Spit','A spitter lobs goo at you'),
    ('nuke',data('powerups')['nuke']['name'],'Pick up a nuke to clear the crowd')]:
    add(key,'Combat',name,when,True)

def ready(name):
    folder = RAW/name
    result = folder/'result.json'
    if not result.exists() or (folder/'recording').exists() or (folder/'reject').exists():
        return None
    for other in ['take.json','failed']:
        f = folder/other
        if f.exists() and f.stat().st_mtime_ns > result.stat().st_mtime_ns:
            return None
    status = json.loads(result.read_text())
    if status['gap'] > 80 or not status['peak']:
        return None
    return status


def publish():
    # A one-film run must leave all other published films alone, even after
    # cleaning the raw frames. The encoder puts replacements in staging first.
    old = {r['id']:r for r in json.loads(INDEX.read_text())} if INDEX.exists() else {}
    rows = []
    for key,info in entries.items():
        record = dict(old.get(key,{}), **info)
        flash = record.get('flash',{})
        for suffix,look in [('', 'normal'),('_dark','dark')]:
            name = key+suffix
            folder = RAW/name
            status = ready(name)
            if not status or not (folder/'seen').exists():
                continue
            for ext in (['mp4'] if suffix else ['mp4','jpg']):
                src = folder/('approved.'+ext)
                if src.exists():
                    src.replace(ROOT/(name+'.'+ext))
            if not (ROOT/(name+'.mp4')).is_file():
                continue
            if suffix:
                record['dark'] = name+'.mp4'
            else:
                record.update(clip=name+'.mp4',poster=name+'.jpg',sounds=status['sounds'])
            flash[look] = {k:status[k] for k in ('general','red','per_s','ok')}
        if 'clip' in record:
            flash['per_s'] = max(flash[k]['per_s'] for k in ('normal','dark') if k in flash)
            flash['ok'] = flash['per_s'] <= 3
            rows.append(dict(record,flash=flash))
    tmp = INDEX.with_suffix('.tmp')
    tmp.write_text(json.dumps(rows,indent=2,ensure_ascii=False)+'\n')
    tmp.replace(INDEX)
    print(len(rows),'effects,',len(rows)+sum('dark' in row for row in rows),'films')


def table(group,prefix,table_name,whens,dark=()):
    for key,when in whens.items():
        add(prefix+'_'+key,group,data(table_name)[key]['name'],when,dark is True or key in dark)

table('Spells','spell','spells',{
    'fireball':'Throw a ball of fire into the crowd','firewall':'Draw a line of fire across the floor',
    'frost_shot':'Freeze the floor ahead','ice_wall':'Aim and raise five blocks of ice',
    'chain_lightning':'Send a bolt jumping between zombies','thunder':'Blow the crowd away with a clap of thunder',
    'smite':'Call down a pillar of light','halo':'Throw a ring that heals friends and burns zombies',
    'toon_trouble':'Roll an anvil and drop it on the crowd','pocket_hole':'Open a hole beneath a crowd',
    'ward':'Hold a wall in front of you and push','bubble':'Keep zombies outside your dome'},True)
for key,name,when in [('blip','Blip','Aim and blink across the room'),('mallet','Giant mallet','Toon Trouble rolls a mallet'),('fizzle','Bad roll','Toon Trouble comes up empty')]:
    add('spell_'+key,'Spells',name,when,True)
table('Spell glow-ups','glow','glowups',{
    'hydra_breath':'Throw three fireballs at once','fireball_big':'Throw a larger fireball',
    'fireball_charge':'Hold Fireball before letting go','fireball_nuke':'Hold Fireball until it reaches full charge',
    'firewall_long':'Draw a longer Fire Wall','fire_burst':'Kill a burning zombie after casting Fire Wall',
    'firewall_leap':'Watch fire spread beyond the wall','ice_big':'Freeze a wider strip of floor',
    'ice_slide':'Keep holding Ice Patch to ride a ribbon of ice','ice_solid':'Freeze zombies in solid blocks',
    'ice_shatter':'Shoot a zombie frozen by Ice Patch','ice_rink':'Ride a ribbon that leaves ice behind',
    'ice_wall_big':'Raise a thicker wall of ice','ice_wall_shards':'Shoot the ice to break off shards',
    'ice_wall_topple':'Cast again to knock the wall over','chain_more':'Chain Lightning reaches more zombies',
    'chain_bullets':'Fire a bullet that jumps to nearby zombies','chain_ball':'A ball of lightning keeps zapping the crowd',
    'thunder_far':'Throw zombies further with Thunder','thunder_wide':'Cast a wider Thunder',
    'thunder_stun':'Stun zombies with Thunder','thunder_round':'Cast Thunder in all directions','beam_wide':'Call down a wider Holy Beam',
    'beam_mark':'Mark zombies that survive Holy Beam','beam_walk':'Holy Beam steps across the ground',
    'halo_big':'Throw a larger Healing Halo','halo_choir':'Cast a halo that boosts damage inside it',
    'halo_save':'Cast a halo that can save a fallen friend','toon_big':'Drop a larger surprise on the crowd',
    'toon_luck':'Roll the dice with better odds','toon_piano':'Drop a piano and make nearby zombies dance',
    'hole_more':'Open a deeper Pocket Hole','hole_heavy':'Drop Big Lads into a Pocket Hole',
    'hole_vortex':'Pull nearby zombies into the hole','ward_wide':'Raise a wider Ward',
    'ward_spikes':'Push zombies with a Ward that hurts them','ward_throw':'Release Ward to send it forward',
    'bubble_big':'Raise a larger Bubble Shield','spiky':'Raise a bubble that hurts attackers',
    'hamster':'Roll forward inside the bubble'},True)
table('Cards','card','cards',{
    'bunny':'Play the card and a pack of bunnies follows you','debt':'Draw extra cards',
    'mat':'A zombie steps on your explosive mat','clamp':'A trap clamps nearby zombies in place',
    'nurse':'Play the card to raise the next zombie you kill','bill':'Lightning strikes the crowd',
    'monitor':'Set out a decoy to draw zombies away','fusion':'Join two creatures together',
    'moth':'Play a card to summon a moth','kettle':'Play a card to summon a kettle',
    'gary':'Trade two creatures to call Gary','rent':'Collect all five pages of the lease'},True)
table('Zombie conditions','status','statuses',{
    'burning':'A zombie catches fire','chilled':'Frost slows a zombie','frozen':'A hit will shatter this zombie',
    'wet':'Water leaves a zombie open to lightning','shocked':'An electric shock stops a zombie',
    'marked':'A marked zombie takes extra damage','flattened':'A heavy blow leaves a zombie paper thin',
    'tiny':'A zombie shrinks to the size of a boot','pinned':'A trap holds a zombie in place',
    'blinded':'A blinded zombie wanders away','iced':'Ice closes around a zombie',
    'dancing':'A zombie stops fighting to dance','pulled':'A hole starts pulling a zombie in',
    'tripped':'A zombie falls on its face','stunned':'Thunder leaves a zombie dazed'},'burning chilled frozen iced shocked marked dancing pulled stunned'.split())
add('status_violet','Zombie conditions','Violet fire','Violet Behaviour sets a zombie alight',True)
for key,name,why in [('gun','Fall','A bullet kills a zombie'),('boom','Flying pieces','A blast tears zombies apart'),
        ('gust','Blown away','A gust sends zombies flying'),('ice','Shattered','A frozen zombie breaks apart'),
        ('burn','Burned','A burning zombie dies'),('flatten','Crushed','A flat zombie falls'),
        ('stomp','Squashed','You step on a tiny zombie')]:
    add('death_'+key,'Zombie deaths',name,why,key in ('boom','burn','ice'))
table('Surfaces','surface','surfaces',{
    'ice':'A sheet of ice covers the floor','water':'Water pools on the floor',
    'live_water':'Lightning runs through a puddle','fire':'Fire spreads across the floor',
    'holy':'A patch of healing light appears','holy_fire':'Fire meets holy ground',
    'hole':'A hole opens in the floor','steam':'Steam rises from the floor',
    'gas':'A cloud of gas settles over the ground','bubble':'A protective bubble forms',
    'tesla_dome':'Lightning charges a bubble','flame_dome':'A bubble catches fire'},True)
words = data('strings/spells') | data('copy/strings') | data('copy/new_strings')
for k,r in data('reactions').items():
    a,b = [words['spells.el_'+r[t]] for t in ('a','b')]
    when = f'{a} meets {b.lower()}'
    if r['when'] in ('hit','status'):
        when = f'{a} hits a {b.lower()} zombie'
    when = {'shatter':'Fire hits a frozen zombie', 'shatter_cold':'Ice hits a burning zombie',
            'paper_planes':'A gust hits a flat zombie','fanned_flames':'A gust fans the flames','splash':'A gust sprays water around',
            'hole_geyser':'Fire enters a hole','tesla_dome':'Lightning hits a bubble',
            'flaming_dome':'Fire hits a bubble','speed_ball':'A rolling bubble crosses ice'}.get(k,when)
    add('react_'+k,'Reactions',r['name'],when,True)
for prefix,group,src,when in [('knife','Knives','knives','Draw the knife, inspect it and slash'),
        ('glove','Gloves','gloves','Inspect your pistol while wearing these gloves'),
        ('drink','Drinks','drinks','Take a drink at the bar'),('drop','Pickups','powerups','Pick up the floating power-up')]:
    for k,r in data(src).items():
        add(prefix+'_'+k,group,r['name'],when,prefix=='drop')
for k,name,when in [('pistol','Long punch','Tap fire to stretch one arm'),('gatling','Rapid punches','Hold fire to keep punching'),
        ('bazooka','Double punch','Aim at a crowd and hit with both hands'),('rocket','Slingshot','Grab a wall and launch yourself')]:
    add('gum_'+k,'Gum',name,when)
add('drop_gun','Pickups','Dropped gun','A spare gun lands at your feet')
add('drop_points','Pickups','Bonus points','A handful of points lands at your feet')
add('grenade','Weapons','Grenade throw','Hold a grenade and throw it into a crowd',True)
for k,name,when in [('hurt','Taking damage','A hit comes from your left'),('low','Low health','You are close to going down'),
        ('hit','Hit markers','Hit a zombie and finish it with a headshot'),('level','Glow-up','Choose a glow-up between rounds'),
        ('round','New round','Another round begins'),('points','Points','A kill earns points')]:
    add('hud_'+k,'HUD',name,when)

for family,src,actions in [
        ('boss','boss',{'rise':'Rises from the drain','wave':'Sends a shockwave across the floor',
        'swipe':'Swipes at nearby players','circles':'Breaks the floor under players','throw':'Throws bodies across the room',
        'scream':'Calls in runners','charge':'Charges down a marked lane','slamwall':'Hits a wall and sees stars',
        'sweep':'Sweeps the room with water jets','pull':'Pulls players towards the drain',
        'rain':'Drops a shower of debris','rage':'Enters a rage as health runs low',
        'hearts':'Grows a shield and a spare heart','blocked':'Blocks a shot with the shield',
        'shieldoff':'Loses the shield when the last heart breaks','stage2':'Changes into the second form',
        'stage3':'Changes into the final form','die':'Disappears down the drain'}),
        ('llama','llama',{'rage':'Gets angry at low health','spawn':'Arrives in a shower of confetti','charge':'Charges down a marked lane',
        'stomp':'Stomps the floor','spit':'Spits sweets into the crowd','burst':'Bursts into confetti'})]:
    group = data('zombies')[src]['name']
    for k,why in actions.items():
        name = {'stage2':'Second form','stage3':'Final form','slamwall':'Wall crash','shieldoff':'Shield breaks',
                'die':'Death','circles':'Floor blasts','blocked':'Blocked shot','spawn':'Arrival'}.get(k,k.capitalize())
        add(family+'_'+k,group,name,group+' '+why[0].lower()+why[1:],True)
for k in ('walker','runner','brute','hound','spitter','say','think','trip'):
    ty = k if k in data('zombies') else 'dummy'
    name = data('zombies')[ty]['name']
    act = {'say':'speaks','think':'pauses to think','trip':'trips','spitter':'spits at you'}.get(k,'climbs out of the ground')
    add('enemy_'+k,'Zombies',name if ty!='dummy' else name+' '+act,name+' '+act)
for k,why in {'decoy':'Blip away and turn to see your cardboard double','elbows':'Knock zombies aside as you land',
              'splat':'Flatten zombies where you land'}.items():
    add('blip_'+k,'Spells',data('blip')['tree'][k]['name'],why,True)
for k,name,when in [
    ('tp','Teleport','A teammate steps through a portal'),('revived','Revive','A downed teammate gets back up'),
    ('respawn','Respawn','A teammate returns to the fight'),('drink','A toast','A teammate takes a drink'),
    ('angel','Guardian angel','A halo saves a teammate'),('wave','Wave','A teammate waves at you'),
    ('dance','Dance','A teammate starts dancing'),('win','Victory dance','The team beats the boss')]:
    add('mate_'+k,'Teammates',name,when,k not in ['wave','dance','drink'])
for k,name,when in [
    ('door','Opening a door','Buy a door to reach the next room'),('boards','Window boards','A window loses boards and gets repaired'),
    ('poweron','Power switch','Turn the lights back on'),('machine_box','Claw Machine','Pay for a random weapon'),
    ('machine_pap','Gun Wash','Wash your current weapon'),('machine_case','Unattended Luggage','Open a case and win a weapon'),
    ('machine_knife','Knife prize','Open a case and win a knife'),('machine_gloves','Glove prize','Open a case and win gloves'),
    ('machine_altar_a','Spell altar','Buy a spell at the altar'),('machine_bench0',data('strings/ui')['bench_title'],'Buy a weapon upgrade'),
    ('machine_perk_jug',data('perks')['jug']['name'],'Buy a perk from the machine'),
    ('machine_toilet','Toilet','Flush the toilet'),('machine_goose','Goose','Bribe the goose three times to get a gun')]:
    add(k,'Rooms and machines',name,when,k not in ('boards','door','machine_toilet','machine_goose'))
add('pet_goose','Companions',data('glowups')['pet_goose']['name'],'Your goose chases and pecks nearby zombies')
add('pet_bees','Companions',data('signatures')['bees']['name'],'A second swarm hunts the next zombie',True)
for k,name,when in [
    ('rune','Lost flip-flop','Collect a lost flip-flop'),('quest','The Big Drain','Return the flip-flops and feed souls to the drain'),
    ('dial','Symbol dial','Turn a dial to the next symbol'),('portal','The Plughole','Solve the dials to open the Plughole'),
    ('descent',data('maps/classic')['rooms']['void']['name'],'The Plughole pulls you down to face the boss'),('win','Victory','The team defeats the boss')]:
    add(k,'Quest',name,when,True)
for k,name,when in [
    ('pump','Blue pump','Hold the wheel to start the pump'),('boiler','Boiler','Turn the wheel to start the boiler'),
    ('wave','Giant wave','A wave sweeps through the pool'),('steam','Steam room','Open the valve to fill the room with steam'),
    ('splash','Slide splash','A splash rises from the bottom of the slide'),('slide','The Big Slide','Walk into the slide and ride down'),('board','Diving board','Jump as the board bends'),
    ('river',words['resort_rooms']['lazy_river']['name'],'Step into the current'),('lift','The Lift','Step through the open doors into the empty shaft'),
    ('slots','Slot machine','Pull the lever and watch the reels stop'),('jackpot','Jackpot','Match three symbols to win a shower of prizes')]:
    add('ride_'+k,'Resort',name,when,k in ('wave','boiler','pump','steam','jackpot','slide'))
add('gunbreak','Weapons','Broken gun','Your weapon breaks in your hands',True)
for key in ('on','off'):
    add('stress_play_'+key,'Flash tests','Four players, flashes '+key,'Rifle shots and grenades meet Chain Lightning, Holy Beam and Fire Wall',True)
    add('stress_'+key,'Flash tests','Flashes '+key,'Grenades, lightning, Holy Beam, the boss and a nuke overlap in a crowd',True)

for key,name,when,glow in [
    ('block','Block','Catch a hit on the lid',True),('bash','Shield bash','Strike with the lid',False),
    ('swing','Quick slash','Swing your knife while holding a gun',False),('reload','Reload','Swap the magazine after a burst',False),
    ('scope','Scope','Look down the scope and fire',True)]:
    add(key,'Weapons',name,when,glow)
for key,name,when in [('hounds','Bad Dogs','A round of Bad Dogs begins'),('roundend','Round over','Finish the last zombie'),
                     ('streak','Kill streak','Kill several zombies in a row'),('deny','Low mana','Try to cast without enough mana')]:
    add('hud_'+key,'HUD',name,when)
for key in ['point','honk']:
    add('mate_'+key,'Teammates',key.capitalize(),'A teammate '+key+'s')
add('duck','Quest','Hidden urn','Shoot a hidden urn',True)
for k,name in [('banana','Emergency Banana'),('candy','Candy'),('coins','Chips')]:
    add('drop_'+k,'Pickups',name,'A zombie drops a prize at your feet')
table('Weapon signatures','signature','signatures',{
    'pistol':'Land five hits to pass damage to other zombies','smg':'Reload after a burst to breathe fire',
    'shotgun':'Shoot from close range to take half the health left','rifle':'Chain headshots for more damage',
    'ak':'Reload after fifteen shots to release steam','minigun':'Fire twenty shots to blow zombies back',
    'crossbow':'Knock survivors off their feet','raygun':'Shoot a chilled zombie to set off another blast',
    'goose':'A goose survives the explosion and distracts zombies','voidstaff':'Every third blast pulls zombies into a puddle',
    'blade':'Strike from the air to bounce back up','golden':'Every third kill drops a pile of coins',
    'seeker':'Kill a group with one rocket to refill the launcher','deagle':'Kill with a headshot to cause a burst',
    'bigiron':'Fire just after drawing the revolver for extra damage','p90':'A kill leaves a cloud of bug spray',
    'famas':'Every tenth kill leaves a warm loaf that draws zombies','m60':'Kills reduce the cost of your next purchase',
    'awp':'A kill stops nearby zombies in their tracks','inlaws':'Shoot the floor to launch yourself backwards',
    'dualies':'Switch targets for extra damage','gust':'The blast leaves a cloud of gas','freezer':'Fire again to shatter the ice and hurt nearby zombies',
    'hole':'The hole spits out what it swallowed','bees':'A kill can start another swarm',
    'shrink':'Step on a tiny zombie to boost damage','yeet':'Throw the gun for repeated explosions',
    'shield':'Each zombie the lid hits takes more damage','cards':'Play enough cards to repeat one',
    'violet':'Spray the floor to leave patches of fire'},'smg crossbow raygun goose voidstaff deagle p90 gust freezer hole bees yeet violet'.split())
for k,why in [('hot_landing','Blip into the crowd and set it alight'),('undo_button','Blip again to return to your starting point')]:
    add('blip_'+k,'Spells',data('glowups')[k]['name'],why,True)

for key,name,when in [
    ('down','Teammate down','A teammate falls and gets back up'),
    ('join','Chat and teammates','A teammate joins, you say hello and they leave'),
    ('chair','Take a seat','Sit down and stand up'),
    ('learn','New spell','Learn a spell and pick up a gun'),
    ('quest','Quest update','Reach the last step of the quest')]:
    add('hud_'+key,'HUD',name,when)
add('death_flame','Zombie deaths','Violet sparks','A zombie dies in violet fire',True)
add('death_fling','Zombie deaths','Rubber punch','A punch sends a zombie flying')
add('blip_house_call','Spells',data('blip')['tree']['house_call']['name'],'Blip to a downed teammate',True)
add('storm','Spells','Storm cloud','A cloud follows you and strikes nearby zombies',True)

# Events with a shared appearance point to a representative take. State delivery
# and lifecycle hooks have no picture of their own.
EVENTS = {
    'hud_down':'down died', 'hud_join':'join chat leave', 'hud_chair':'chair',
    'hud_learn':'learn loot toast', 'hud_quest':'quest', 'hud_roundend':'roundend',
    'machine_goose':'goose','machine_toilet':'toilet','duck':'duck','machine_perk_jug':'buy',
    'drop_maxammo':'ammo', 'mate_angel':'angel', 'drink_sea_legs':'bar drink_end',
    'machine_bench0':'bench', 'gun_blade':'blade', 'spell_blip':'blip', 'block':'block lid_block',
    'boards':'board','boom_grenade':'boom','signature_inlaws':'boon push',
    'boss_scream':'boss drain','card_bill':'card card_local cfx deck','machine_case':'case case_got case_shared unbox',
    'spell_fireball':'cast spell','chain':'chain','ride_splash':'slide','ride_pump':'crank pump','dial':'dial','hud_hurt':'dmg',
    'glow_spiky':'dome','door':'door','enemy_say':'dummy','mate_dance':'emote',
    'spell_pocket_hole':'fall rain','gun_pistol':'fire zhit','gun_violet':'flame flame_local flame_stop',
    'gun_freezer':'cold_ray cold_local cold_stop cold_snap',
    'gum_rocket':'fling','hud_level':'glow','gum_gatling':'gum','gunbreak':'gunbreak',
    'glow_ice_slide':'ice','status_violet':'ignite','ride_board':'landed spring',
    'gun_shield':'lid lid_state lid_throw','llama_spit':'llama','machine_pap':'machine pap',
    'grenade':'nade','hud_deny':'nocast','poweron':'poweron','nuke':'powerup','hud_points':'pts',
    'react_big_freeze':'react','mate_respawn':'respawn','mate_revived':'revived',
    'hud_round':'round','rune':'rune','slam':'slam','swing':'slash','ride_slots':'slot',
    'quest':'soul','spit':'spit','machine_altar_a':'spot spot_press',
    'pet_goose':'pets','blip_decoy':'summon','surface_fire':'surf','ride_wave':'surge','gun_bees':'swarm',
    'mate_tp':'tp','spell_ice_wall':'wall','spell_ward':'ward','win':'win',
    'gun_gust':'wonder wonder_local','death_gun':'zdie zkilled','enemy_walker':'zspawn'
}
STATE = 'cd g phase player_gone roster stow_hands welcome zgone'.split()


def check():
    import re
    rows = json.loads(INDEX.read_text())
    found = {row['id'] for row in rows}
    assert len(rows)==len(found)
    problems = []
    for prefix,table_name in [('gun','weapons'),('signature','signatures'),('spell','spells'),('glow','glowups'),
          ('status','statuses'),('surface','surfaces'),('react','reactions'),('card','cards'),('glove','gloves'),
          ('knife','knives'),('drink','drinks'),('drop','powerups'),('gum','gum')]:
        for k,row in data(table_name).items():
            if (prefix=='spell' and row.get('off')) or (prefix=='glow' and not row.get('spell')) or (prefix=='gum' and k in ('cap','rules')):
                continue
            if prefix+'_'+k not in entries:
                problems.append(f'Unlisted {table_name}.{k}')
    observed = {k for d in ['client','world/view','ui/hud'] for p in Path(d).rglob('*.gd')
                for k in re.findall(r'\b\w+\.on\("([^"]+)"',p.read_text())}
    hud = Path('ui/hud/hud_events.gd').read_text().split('var map: Dictionary = {',1)[1].split('}',1)[0]
    observed.update(re.findall(r'"(\w+)":\s*_',hud))
    new = observed-set(STATE)-set(' '.join(EVENTS.values()).split())
    if new:
        problems.append('Unmapped events '+', '.join(sorted(new)))
    # A new kind on an existing event needs a film of its own too.
    summons = {'bread':'signature_famas','goose':'pet_goose','bees':'pet_bees',
               'storm':'storm','cutout':'blip_decoy'}
    def summon_kinds(value):
        if isinstance(value, dict):
            if value.get('do')=='summon':
                yield value.get('what')
            for child in value.values():
                yield from summon_kinds(child)
        elif isinstance(value,list):
            for child in value:
                yield from summon_kinds(child)
    for path in Path('data').glob('*.json'):
        if '"summon"' in (raw := path.read_text()):
            for kind in set(summon_kinds(json.loads(raw))):
                if summons.get(kind) not in entries:
                    problems.append('Unlisted summon '+str(kind)+' in '+str(path))
    boss = {'boss_'+m for stage in data('boss')['pool'] for m in stage}
    for family,source in [('boss','rot_body.gd'),('llama','llama_view.gd')]:
        actions = Path('client/boss',source).read_text().split('func act(',1)[1].split('\nfunc ',1)[0]
        for action in re.findall(r'^\t\t"(\w+)":',actions,re.M):
            if family=='boss' and action in ('stage','stomp'):
                action = {'stage':'stage2','stomp':'circles'}[action]
            boss.add(family+'_'+action)
    for k in set(EVENTS) | boss:
        if k not in entries:
            problems.append('Missing event film '+k)
    for k,row in data('blip')['tree'].items():
        if any('do' in e for e in row.get('effects',[])) and 'blip_'+k not in entries:
            problems.append('Missing Blip upgrade '+k)
    for k in data('zombies'):
        if k not in ['boss','llama','dummy','heart'] and 'enemy_'+k not in entries:
            problems.append('Missing zombie '+k)
    for row in rows:
        key = row['id']
        if key not in entries or not row['when'] or '—' in row['name']+row['when'] or not isinstance(row.get('sounds'),list):
            problems.append('Bad row '+key)
        if key in entries and any(row.get(field)!=value for field,value in entries[key].items()):
            problems.append('Stale name or description '+key)
        flash = row.get('flash',{})
        peaks = []
        for look in (['normal','dark'] if 'dark' in row else ['normal']):
            measure = flash.get(look,{})
            peak = max(measure.get('general',-1),measure.get('red',-1))
            if peak < 0 or measure.get('per_s')!=peak or measure.get('ok')!=(peak<=3):
                problems.append('Bad flash counts '+key+' '+look)
            peaks.append(peak)
        if flash.get('per_s')!=max(peaks) or flash.get('ok')!=(max(peaks)<=3):
            problems.append('Bad flash summary '+key)
        for field in ('clip','poster','dark'):
            if field in row or field!='dark':
                p = ROOT/row.get(field,'')
                if not p.is_file() or p.stat().st_size<1000:
                    problems.append('Missing '+str(p))
        if not flash.get('ok',True):
            print('Over 3 pairs/s',key,row['flash'])
    missing = sorted(set(entries)-found)
    dark = sorted(night-{r['id'] for r in rows if r.get('dark')})
    if missing: problems.append('Missing films '+', '.join(missing))
    if dark: problems.append('Missing dark films '+', '.join(dark))
    print(len(observed),'events,',len(entries),'effects expected,',len(rows),'listed,',len(rows)+sum('dark' in r for r in rows),'films')
    if problems:
        print('\n'.join(problems))
        raise SystemExit(1)


def review(names):
    """Build sheets, but require explicit approval before replacing a published take."""
    from PIL import Image
    pending = []
    for name in names:
        folder = RAW/name
        if not ready(name):
            print('Retake or missing:', name)
        elif (folder/'review.jpg').exists() and not (folder/'seen').exists():
            pending.append(name)
    for i in range(0,len(pending),14):
        group = pending[i:i+14]
        sheet = Image.new('RGB',(1440,108*len(group)))
        for j,name in enumerate(group):
            sheet.paste(Image.open(RAW/name/'review.jpg'),(0,j*108))
        path = RAW/('review-%03d.jpg' % (i//14+1))
        sheet.save(path,quality=94)
        print(path,' '.join(group))


def batches(names):
    # Independent sessions for rides and the final HUD choice. Separate long-lived
    # summons, lingering surfaces and casts by unrelated takes whenever possible.
    names = list(names)
    def take(*prefixes):
        batch = [k for k in names if k.startswith(prefixes)]
        for key in batch:
            names.remove(key)
        return batch
    yield take('ride_')
    yield take('descent')
    hud = take('hud_')
    yield sorted(hud,key=lambda k:k=='hud_level')
    yield take('door','boards','poweron','rune','dial','quest','portal','duck','machine_')
    yield take('boss_','llama_','win')
    yield take('mate_','enemy_','blip_','storm')
    yield take('status_','death_','surface_','react_')
    yield take('knife_','glove_','drink_','gum_')
    yield take('drop_')
    yield sorted(take('stress_'),key=lambda k:k.startswith('stress_play_'))
    sigs = take('signature_')
    yield sorted(sigs,key=lambda k:k=='signature_bees')
    cards = take('card_')
    spells = take('spell_','glow_')
    guns = take('gun_', 'boom_')
    for k in ('gun_bees','gun_hole','gun_cards'):
        if k in guns:
            guns.remove(k)
            names.append(k)
    # A wall or bubble still in the simulation can spoil a shot from the same spot.
    from itertools import zip_longest
    yield [key for pair in zip_longest(spells,guns) for key in pair if key]
    yield sorted(names,key=lambda k:k=='gun_bees')
    yield sorted(cards,key=lambda k: {'card_nurse':-1,'card_bunny':1,'card_fusion':2}.get(k,0))


def record(names):
    import os, subprocess, threading
    from concurrent.futures import ThreadPoolExecutor
    from gallery_media import pending, encode
    RAW.mkdir(parents=True,exist_ok=True)
    done = threading.Event()
    def convert():
        while True:
            last = done.is_set()
            for f in pending():
                if f.parent.name not in names:
                    continue
                try:
                    encode(f)
                except (OSError, ValueError, RuntimeError) as exc:
                    f.with_name('failed').write_text(str(exc))
                    print('Retake', f.parent.name, exc)
            if last:
                return
            done.wait(0.6)
    def lane(dark):
        ids = [name.removesuffix('_dark') for name in names if name.endswith('_dark')==dark]
        failures = []
        for batch in batches(ids):
            if not batch:
                continue
            flags = ['--look=dark'] if dark else []
            if batch[0].startswith('ride_'):
                flags += ['--map=resort','--seed=28']
            args = [os.getenv('GODOT','godot'),'--path','.','--','--dev','--scenario=gallery',
                    '--port='+str(8440+int(dark)),'--res=960x540','--uncapped','--only='+','.join(batch)]
            for key in batch:
                folder = RAW/(key+('_dark' if dark else ''))
                (folder/'reject').unlink(missing_ok=True)
                (folder/'failed').unlink(missing_ok=True)
            if subprocess.run(args+flags).returncode:
                failures.extend(batch)
        return failures
    worker = threading.Thread(target=convert)
    worker.start()
    try:
        with ThreadPoolExecutor(max_workers=2) as pool:
            failed = sum(pool.map(lane,[False,True]),[])
    finally:
        done.set()
        worker.join()
    review(names)
    if failed or any(not ready(k) for k in names):
        raise SystemExit('Check the scenario output and retake failures before approval.')


def verify_media():
    import subprocess
    from concurrent.futures import ThreadPoolExecutor
    from PIL import Image
    def probe(name):
        path = ROOT/name
        with path.open('rb') as f:
            header = f.read(65536)
            assert 0 < header.find(b'moov') < header.find(b'mdat'), name
        info = json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries',
            'stream=codec_name,pix_fmt,width,height,duration,r_frame_rate','-of','json',str(path)]))
        video,audio = info['streams']
        assert video['codec_name']=='h264' and video['pix_fmt']=='yuv420p', name
        assert (video['width'],video['height'],video['r_frame_rate'])==(960,540,'30/1'), name
        assert 2<=float(video['duration'])<=8 and audio['codec_name']=='aac', name
        assert abs(float(audio['duration'])-float(video['duration']))<0.08, name
    paths = []
    for row in json.loads(INDEX.read_text()):
        with Image.open(ROOT/row['poster']) as im:
            assert im.size==(960,540),row['id']
            im.verify()
        paths.extend(row[k] for k in ['clip','dark'] if k in row)
    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(probe,paths))
    print(len(paths),'stream and faststart checks passed')


def main(args):
    if not args:
        raise SystemExit('Usage: tools/gallery.sh ID... | all | flashes | review [ID...] | approve TAKE... | check [--media]')
    options = [k+suffix for k in entries for suffix in (['','_dark'] if k in night else [''])]
    cmd = args[0].removeprefix('--')
    if cmd=='check':
        if '--media' in args:
            verify_media()
        return check()
    if cmd=='flashes':
        takes = [k for k in options if k.startswith('stress_')]
        record(takes)
        over = []
        for name in takes:
            result = ready(name)
            limit = 1 if '_off' in name else 3
            print(name, 'general',result['general'],'red',result['red'],'limit',limit)
            if result['per_s']>limit:
                over.append(name)
        if over:
            raise SystemExit('Flash limit exceeded in '+', '.join(over))
        return
    if cmd=='publish':
        return publish()
    if cmd in ('approve','review'):
        names = args[1:] or ([n for n in options if (RAW/n/'review.jpg').exists()] if cmd=='review' else [])
        if not names or set(names)-set(options):
            raise SystemExit('Pass exact take IDs from the contact sheet, including _dark where applicable.')
        if cmd=='review':
            return review(names)
        for name in names:
            folder = RAW/name
            if not ready(name) or not (folder/'review.jpg').is_file():
                raise SystemExit('Take needs review or a retake: '+name)
            (folder/'seen').touch()
        return publish()
    if cmd=='all':
        return record(options)
    if set(args)-set(options):
        raise SystemExit('Unknown IDs: '+', '.join(sorted(set(args)-set(options))))
    record([n for n in options if n in args or n.removesuffix('_dark') in args])


if __name__ == '__main__':
    main(sys.argv[1:])
