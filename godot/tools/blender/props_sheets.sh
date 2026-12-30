#!/bin/bash
# Read back the exported GLBs. Set THREADS to cap CPU usage on a shared host.
set -eu
cd "$(dirname "$0")/../.."
mkdir -p .shots/props
sheet() {
    if [ "$#" -gt 0 ] && [ -n "${SHEETS:-}" ] && [[ " $SHEETS " != *" $1 "* ]]; then return; fi
    blender -b -t "${THREADS:-6}" --python-exit-code 1 -P tools/blender/props_sheet.py -- "$@" >".shots/props/$1.log" 2>&1
}
sheet fixes 4 barrel keg net buoy slot_machine tiki_bar pipe chips dial_eye dial_duck dial_crown dial_rat dial_hand dial_moon case_drop:open pickup_carpenter
sheet claw 3 box box:walk box_spot
sheet toys 4 case_stash case_stash:open portal exit shrine rune dial wallbuy case_drop case_knife case_glove chair toilet goose_stand banana case_drop:open box box:walk
sheet pickups 5 pickup_maxammo pickup_insta pickup_double pickup_nuke pickup_carpenter pickup_zoomies pickup_firesale pickup_crate pickup_gum pickup_banana
sheet shop 3 machine bench power
sheet perks 3 perk_jug perk_speed perk_dtap perk_revive perk_stam perk_mana perk_bounce perk_magnet perk_luck
sheet blocks 4 barricade_small barricade_medium barricade_large rubble_small rubble_medium rubble_large bridge_end_left bridge_end_right sign_left sign_right sign_up neon_frame neon_tall puddle puddle_long puddle_slime
sheet town 6 table stool bar bottle bottles keg piano bench_park statue fountain lamp lamp_post cart vat valve conveyor bed trolley surgery curtain bookshelf stack globe ladder
sheet pier 6 crate barrel barrels drum net boat buoy rope bollard coffin candles urn duck duck_stall balloon_cart bumper_car chips washer
sheet resort 4 tiki_bar luggage_cart reception_desk slot_machine game wedding_arch pew buffet hob freezer_door boiler pipe pipe_elbow towels vending suitcase
sheet pool 5 lounger parasol palm palm_small pool_float pool_duck noodles slide_tower slide_straight slide_curve slide_exit diving_board lifeguard_chair
sheet schools 4 altar_fire altar_ice altar_lightning altar_holy altar_toon altar_shield altar_tutor machine
# Optional baseline comparison for a checkout with the reference assets.
if [ -f assets/orig/models/box.glb ]; then
    sheet old 4 box perk pap shrine altar statue chair bed crate bookshelf barrel coffin
fi
