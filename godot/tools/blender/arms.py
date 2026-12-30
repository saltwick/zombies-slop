"""blender -b --factory-startup --python-exit-code 1 -P tools/blender/arms.py [-- id ...]"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from arms_kit import init, save, publish
from arms_classics import classic
from arms_gloves import gloves, OUTFITS

from arms_box import ak, p90, famas, mini, crossbow, yeet, m60, awp
from arms_sidearms import big, over, inlaws, dual
from arms_oddities import ray, goose, trophy, seeker, scratch, royal
from arms_wonder import gust, freezer, hole, bees, shrink, violet
from arms_props import shield, cards, projectile, extra
from arms_cutlery import knife, TOOLS
init()
recipes={'pistol':classic,'smg':classic,'shotgun':classic,'rifle':classic,'plain':gloves}
recipes.update(ak=ak,p90=p90,famas=famas,minigun=mini,crossbow=crossbow,yeet=yeet,m60=m60,awp=awp)
recipes.update(bigiron=big,deagle=over,inlaws=inlaws,dualies=dual)
recipes.update(raygun=ray,goose=goose,golden=trophy,seeker=seeker,blade=scratch,voidstaff=royal)
recipes.update(gust=gust,freezer=freezer,hole=hole,bees=bees,shrink=shrink,violet=violet)
recipes.update(shield=shield,cards=cards)
recipes.update({"proj_"+k:projectile for k in "goose seeker crossbow grenade voidstaff freezer bees gum hole raygun gust shrink".split()})
recipes.update({k:extra for k in "card_back card_back_rare card_back_pack magazine magazine_drum shell shell_rifle shell_shotgun".split()})
recipes.update({k:knife for k in TOOLS})
recipes.update({k:gloves for k in OUTFITS})
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else recipes
for name in args:
    recipes[name](name)
    save(name)
publish()
