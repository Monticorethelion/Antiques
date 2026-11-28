"""Default material texture per item (applied to every large part unless the part passes mat=...)."""
ITEM_MAT = {
    "larkspur_teapot": "glaze", "larkspur_creamer": "glaze", "larkspur_sugar_bowl": "glaze", "larkspur_cake_stand": "glaze",
    "larkspur_vase": "glaze", "hollis_bluebird_teacup": "glaze", "hollis_bluebird_saucer": "glaze", "hollis_bluebird_teapot": "glaze",
    "hollis_bluebird_creamer": "glaze", "uranium_candy_dish": "glass", "souvenir_mug": "glaze",
    "tin_robot": "tin", "tin_rocket": "tin", "tin_mouse": "tin", "tin_carousel": "tin", "teddy_bear": "felt",
    "whirligig_spinning_top": "tin",
    "odette_hand_mirror": "enamel", "odette_hairbrush": "enamel", "odette_powder_jar": "glass", "odette_atomiser": "glass",
    "music_box": "wood", "ceramic_poodle": "glaze",
    "postcard_falls": "paper", "postcard_hotel": "paper", "postcard_riverboat": "paper", "postcard_mainstreet": "paper",
    "postcard_mill": "paper", "merriweather_vol1": "paper", "merriweather_vol2": "paper", "merriweather_vol3": "paper",
    "paperback_bundle": "paper",
    "meadowlark_flour": "enamel", "meadowlark_sugar": "enamel", "meadowlark_coffee": "enamel", "meadowlark_tea": "enamel",
    "cast_iron_skillet": "iron", "enamel_coffee_pot": "enamel", "copper_jelly_mould": "brass",
    "marguerite_brooch": "gold", "marguerite_earrings": "gold", "signet_ring": "gold",
    "charm_bracelet": "silver", "cameo_pendant": "gold", "bakelite_bangles": "plastic",
    "ridgeway_hand_drill": "iron", "ridgeway_spirit_level": "wood", "ridgeway_jack_plane": "iron",
    "crestline_oil_sign": "enamel", "rooster_weathervane": "bronze", "dairy_enamel_sign": "enamel",
    "cobbler_boot_sign": "painted_wood", "railway_lantern": "iron",
    "rocking_chair": "wood", "piecrust_table": "wood", "steamer_trunk": "wood", "club_armchair": "leather",
    "mahogany_secretary": "wood", "milking_stool": "painted_wood",
    "river_landscape": "canvas", "oval_portrait": "canvas", "bronze_heron": "bronze", "needlework_sampler": "fabric",
    "paint_by_number": "canvas", "duck_decoy": "painted_wood", "stained_glass_panel": "glass",
    "felt_fedora": "felt", "beaded_evening_bag": "fabric", "western_boots": "leather", "cloche_hat": "felt",
    "silk_scarf": "fabric", "leather_satchel": "leather", "chore_jacket": "fabric",
    "mantel_clock": "wood", "pocket_watch": "gold", "tube_radio": "plastic", "rotary_phone": "plastic",
    "schoolhouse_clock": "wood", "box_camera": "leather", "typewriter": "enamel",
}

# a few small pieces are drawn small in their canvas; nudge them up so grids read evenly
ITEM_SCALE = {"meadowlark_tea": 1.3, "meadowlark_sugar": 1.15, "meadowlark_coffee": 1.08}
