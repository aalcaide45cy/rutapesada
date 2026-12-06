class_name TruckDB
extends RefCounted
## Los 50 camiones del juego (marcas y modelos ficticios) y sus mejoras.
## Este archivo lo genera tools/gen_db.py a partir de las fichas y de las medidas de cada sprite:
##  art.arches = centro X de cada paso de rueda (px de la textura), art.r = radio del paso,
##  art.cy = Y del centro de rueda, art.rear/front = centro del grupo de ejes trasero/delantero.

const ART_DIR := "res://art/trucks/"
const ARCH_R_GAME := 20.0        # radio del paso de rueda en px de juego (rueda de 24 px)
const ARCH_CY_GAME := 44.6       # Y local del chasis donde queda el centro de la rueda dibujada

const CLASSES := {
	"ligera": "Regional ligera",
	"ruta": "Larga distancia",
	"morro": "Morro largo",
	"obra": "Todoterreno de obra",
	"especial": "Gran tonelaje",
}

## [id, nombre, descripción, nivel máximo]
const UPGRADES := [
	["motor", "Motor", "+7 % de par por nivel", 3],
	["caja", "Caja y retarder", "Cambios más rápidos y retarder más fuerte", 3],
	["neumaticos", "Compuesto de neumáticos", "+4 % de agarre en cualquier firme por nivel", 3],
	["suspension", "Suspensión", "+3 cm de altura máxima por nivel", 3],
	["frenos", "Frenos", "+10 % de frenada y menos calentamiento", 3],
	["deposito", "Depósito", "+20 % de capacidad por nivel", 3],
	["chasis", "Chasis reforzado", "−15 % de daños por nivel", 3],
]
const UPGRADE_COST := [0.08, 0.14, 0.24]   # fracción del precio del camión

const TRUCKS := [
	{"id": "bravia_c280", "name": "Bravia C280", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 280, "torque": 1300, "gears": 8, "mass_t": 6.5, "max_load_t": 12, "tank_l": 300, "cons_l100": 27.8, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 55, "price": 18000, "level": 1, "art": {"w": 1024, "h": 557, "arches": [166.4, 778.7], "rear": 166.4, "front": 778.7, "cy": 535.6, "r": 115.9, "stack": null, "roof": [803, 0], "xl": 0, "xr": 1023, "head": [1012, 315]}},
	{"id": "nordhal_u310", "name": "Nordhal U310", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 290, "torque": 1350, "gears": 8, "mass_t": 6.7, "max_load_t": 13, "tank_l": 316, "cons_l100": 28.8, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 57, "price": 20500, "level": 1, "art": {"w": 1024, "h": 559, "arches": [176.2, 798.8], "rear": 176.2, "front": 798.8, "cy": 515.2, "r": 110.5, "stack": [627, 17], "roof": [606, 0], "xl": 0, "xr": 1023, "head": [1012, 305]}},
	{"id": "castor_m300", "name": "Castor M300", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 310, "torque": 1450, "gears": 8, "mass_t": 6.9, "max_load_t": 14, "tank_l": 333, "cons_l100": 30.4, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 60, "price": 23500, "level": 2, "art": {"w": 1024, "h": 536, "arches": [168.9, 793.3], "rear": 168.9, "front": 793.3, "cy": 521.0, "r": 111.1, "stack": [592, 9], "roof": [580, 0], "xl": 0, "xr": 1023, "head": [1017, 309]}},
	{"id": "iberus_r320", "name": "Iberus R320", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 320, "torque": 1450, "gears": 8, "mass_t": 7.2, "max_load_t": 15, "tank_l": 350, "cons_l100": 31.5, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 63, "price": 26000, "level": 2, "art": {"w": 1024, "h": 544, "arches": [172.2, 792.9], "rear": 172.2, "front": 792.9, "cy": 508.7, "r": 105.9, "stack": null, "roof": [747, 70], "xl": 1, "xr": 1023, "head": [1014, 307]}},
	{"id": "kroner_e340", "name": "Kroner E340", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 330, "torque": 1500, "gears": 8, "mass_t": 7.4, "max_load_t": 16, "tank_l": 366, "cons_l100": 32.5, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 66, "price": 28500, "level": 2, "art": {"w": 1024, "h": 557, "arches": [165.8, 771.1], "rear": 165.8, "front": 771.1, "cy": 509.4, "r": 94.8, "stack": null, "roof": [609, 1], "xl": 0, "xr": 1023, "head": [1016, 329]}},
	{"id": "halcon_d350", "name": "Halcón D350", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 350, "torque": 1600, "gears": 12, "mass_t": 7.6, "max_load_t": 18, "tank_l": 383, "cons_l100": 34.1, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 68, "price": 31500, "level": 3, "art": {"w": 1024, "h": 562, "arches": [148.8, 749.1], "rear": 148.8, "front": 749.1, "cy": 535.6, "r": 105.0, "stack": null, "roof": [807, 1], "xl": 0, "xr": 1023, "head": [1014, 336]}},
	{"id": "ventisca_l360", "name": "Ventisca L360", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 360, "torque": 1650, "gears": 12, "mass_t": 7.8, "max_load_t": 19, "tank_l": 400, "cons_l100": 35.1, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 71, "price": 34000, "level": 3, "art": {"w": 1024, "h": 562, "arches": [158.5, 754.4], "rear": 158.5, "front": 754.4, "cy": 508.2, "r": 106.3, "stack": [605, 26], "roof": [593, 17], "xl": 1, "xr": 1023, "head": [1020, 306]}},
	{"id": "atlas_t370", "name": "Atlas T370", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 370, "torque": 1700, "gears": 12, "mass_t": 8.1, "max_load_t": 20, "tank_l": 416, "cons_l100": 36.1, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 74, "price": 36500, "level": 3, "art": {"w": 1024, "h": 549, "arches": [156.8, 755.6], "rear": 156.8, "front": 755.6, "cy": 523.3, "r": 103.0, "stack": [610, 44], "roof": [816, 10], "xl": 0, "xr": 1023, "head": [1012, 327]}},
	{"id": "bravia_c390", "name": "Bravia C390", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 390, "torque": 1800, "gears": 12, "mass_t": 8.3, "max_load_t": 21, "tank_l": 433, "cons_l100": 37.8, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 77, "price": 39500, "level": 4, "art": {"w": 1024, "h": 563, "arches": [157.3, 736.8], "rear": 157.3, "front": 736.8, "cy": 520.3, "r": 101.9, "stack": [585, 30], "roof": [574, 20], "xl": 1, "xr": 1023, "head": [1021, 326]}},
	{"id": "nordhal_u400", "name": "Nordhal U400", "cls": "ligera", "cls_name": "Regional ligera", "axles": 2, "drive": "4x2", "hp": 400, "torque": 1850, "gears": 12, "mass_t": 8.5, "max_load_t": 22, "tank_l": 450, "cons_l100": 38.8, "vmax": 85, "susp_min": 30, "susp_max": 58, "durability": 80, "price": 42000, "level": 4, "art": {"w": 1024, "h": 552, "arches": [155.8, 832.1], "rear": 155.8, "front": 832.1, "cy": 530.8, "r": 103.1, "stack": [393, 13], "roof": [605, 24], "xl": 0, "xr": 1023, "head": [1013, 334]}},
	{"id": "castor_x420", "name": "Castor X420", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 420, "torque": 1950, "gears": 12, "mass_t": 7.5, "max_load_t": 24, "tank_l": 600, "cons_l100": 35.0, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 55, "price": 48000, "level": 3, "art": {"w": 1024, "h": 579, "arches": [155.8, 754.2], "rear": 155.8, "front": 754.2, "cy": 531.3, "r": 92.4, "stack": null, "roof": [550, 1], "xl": 0, "xr": 1023, "head": [1021, 355]}},
	{"id": "nordhal_g440", "name": "Nordhal G440", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 430, "torque": 2000, "gears": 12, "mass_t": 7.7, "max_load_t": 25, "tank_l": 627, "cons_l100": 36.0, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 57, "price": 52500, "level": 4, "art": {"w": 1024, "h": 577, "arches": [148.2, 771.2], "rear": 148.2, "front": 771.2, "cy": 541.8, "r": 93.5, "stack": null, "roof": [789, 3], "xl": 1, "xr": 1023, "head": [1023, 364]}},
	{"id": "kroner_s460", "name": "Kroner S460", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 450, "torque": 2050, "gears": 12, "mass_t": 7.9, "max_load_t": 25, "tank_l": 654, "cons_l100": 37.6, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 59, "price": 56500, "level": 4, "art": {"w": 1024, "h": 572, "arches": [165.9, 769.8], "rear": 165.9, "front": 769.8, "cy": 530.8, "r": 94.3, "stack": null, "roof": [562, 3], "xl": 0, "xr": 1022, "head": [1021, 351]}},
	{"id": "iberus_v470", "name": "Iberus V470", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 460, "torque": 2100, "gears": 12, "mass_t": 8.0, "max_load_t": 26, "tank_l": 681, "cons_l100": 38.5, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 61, "price": 61000, "level": 5, "art": {"w": 1024, "h": 581, "arches": [138.5, 748.0], "rear": 138.5, "front": 748.0, "cy": 521.4, "r": 90.6, "stack": null, "roof": [604, 0], "xl": 0, "xr": 1023, "head": [1018, 349]}},
	{"id": "bravia_x480", "name": "Bravia X480", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 470, "torque": 2150, "gears": 12, "mass_t": 8.2, "max_load_t": 27, "tank_l": 709, "cons_l100": 39.4, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 64, "price": 65500, "level": 5, "art": {"w": 1024, "h": 587, "arches": [143.8, 763.2], "rear": 143.8, "front": 763.2, "cy": 550.0, "r": 97.0, "stack": null, "roof": [549, 2], "xl": 0, "xr": 1023, "head": [1020, 365]}},
	{"id": "halcon_s500", "name": "Halcón S500", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 480, "torque": 2200, "gears": 12, "mass_t": 8.4, "max_load_t": 28, "tank_l": 736, "cons_l100": 40.4, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 66, "price": 70000, "level": 6, "art": {"w": 1024, "h": 581, "arches": [156.4, 768.3], "rear": 156.4, "front": 768.3, "cy": 537.8, "r": 98.5, "stack": null, "roof": [590, 0], "xl": 0, "xr": 1023, "head": [1022, 350]}},
	{"id": "ventisca_a510", "name": "Ventisca A510", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 500, "torque": 2300, "gears": 12, "mass_t": 8.6, "max_load_t": 28, "tank_l": 763, "cons_l100": 42.0, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 68, "price": 74000, "level": 6, "art": {"w": 1024, "h": 566, "arches": [154.8, 778.4], "rear": 154.8, "front": 778.4, "cy": 520.9, "r": 96.2, "stack": null, "roof": [587, 0], "xl": 0, "xr": 1023, "head": [1019, 338]}},
	{"id": "atlas_r520", "name": "Atlas R520", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 510, "torque": 2350, "gears": 12, "mass_t": 8.8, "max_load_t": 29, "tank_l": 790, "cons_l100": 43.0, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 70, "price": 78500, "level": 7, "art": {"w": 1024, "h": 547, "arches": [158.9, 830.7], "rear": 158.9, "front": 830.7, "cy": 523.0, "r": 106.9, "stack": [559, 18], "roof": [691, 1], "xl": 1, "xr": 1022, "head": [1018, 319]}},
	{"id": "castor_x530", "name": "Castor X530", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 520, "torque": 2400, "gears": 12, "mass_t": 9.0, "max_load_t": 30, "tank_l": 818, "cons_l100": 43.9, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 73, "price": 83000, "level": 7, "art": {"w": 1024, "h": 590, "arches": [147.0, 812.7], "rear": 147.0, "front": 812.7, "cy": 555.0, "r": 93.7, "stack": null, "roof": [606, 29], "xl": 0, "xr": 1022, "head": [1021, 376]}},
	{"id": "kroner_s540", "name": "Kroner S540", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 530, "torque": 2450, "gears": 12, "mass_t": 9.1, "max_load_t": 31, "tank_l": 845, "cons_l100": 44.8, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 75, "price": 87500, "level": 8, "art": {"w": 1024, "h": 568, "arches": [157.1, 793.9], "rear": 157.1, "front": 793.9, "cy": 519.3, "r": 87.1, "stack": null, "roof": [602, 9], "xl": 0, "xr": 1023, "head": [1022, 353]}},
	{"id": "nordhal_g550", "name": "Nordhal G550", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 550, "torque": 2550, "gears": 12, "mass_t": 9.3, "max_load_t": 31, "tank_l": 872, "cons_l100": 46.4, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 77, "price": 91500, "level": 8, "art": {"w": 1024, "h": 591, "arches": [147.4, 752.3], "rear": 147.4, "front": 752.3, "cy": 549.3, "r": 94.2, "stack": null, "roof": [545, 3], "xl": 1, "xr": 1023, "head": [1023, 370]}},
	{"id": "iberus_v560", "name": "Iberus V560", "cls": "ruta", "cls_name": "Larga distancia", "axles": 2, "drive": "4x2", "hp": 560, "torque": 2600, "gears": 12, "mass_t": 9.5, "max_load_t": 32, "tank_l": 900, "cons_l100": 47.4, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 80, "price": 96000, "level": 9, "art": {"w": 1024, "h": 587, "arches": [138.2, 751.5], "rear": 138.2, "front": 751.5, "cy": 535.2, "r": 91.0, "stack": null, "roof": [564, 2], "xl": 0, "xr": 1023, "head": [1016, 362]}},
	{"id": "atlas_h450", "name": "Atlas H450", "cls": "morro", "cls_name": "Morro largo", "axles": 3, "drive": "6x4", "hp": 450, "torque": 2050, "gears": 12, "mass_t": 8.5, "max_load_t": 28, "tank_l": 600, "cons_l100": 42.3, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 55, "price": 70000, "level": 5, "art": {"w": 1024, "h": 501, "arches": [104.4, 274.9, 892.4], "rear": 189.6, "front": 892.4, "cy": 472.1, "r": 70.5, "stack": [682, 61], "roof": [737, 177], "xl": 0, "xr": 1022, "head": [1013, 338]}},
	{"id": "halcon_c480", "name": "Halcón C480", "cls": "morro", "cls_name": "Morro largo", "axles": 3, "drive": "6x4", "hp": 470, "torque": 2150, "gears": 12, "mass_t": 8.8, "max_load_t": 30, "tank_l": 642, "cons_l100": 44.1, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 58, "price": 80000, "level": 6, "art": {"w": 1024, "h": 536, "arches": [107.0, 293.3, 890.3], "rear": 200.1, "front": 890.3, "cy": 517.2, "r": 76.6, "stack": [695, 67], "roof": [721, 157], "xl": 0, "xr": 1023, "head": [1022, 371]}},
	{"id": "bravia_n500", "name": "Bravia N500", "cls": "morro", "cls_name": "Morro largo", "axles": 3, "drive": "6x4", "hp": 500, "torque": 2300, "gears": 12, "mass_t": 9.1, "max_load_t": 31, "tank_l": 685, "cons_l100": 46.6, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 62, "price": 90000, "level": 7, "art": {"w": 1024, "h": 482, "arches": [102.7, 264.3, 849.6], "rear": 183.5, "front": 849.6, "cy": 445.0, "r": 63.9, "stack": null, "roof": [709, 111], "xl": 0, "xr": 1023, "head": [1011, 323]}},
	{"id": "castor_b520", "name": "Castor B520", "cls": "morro", "cls_name": "Morro largo", "axles": 3, "drive": "6x4", "hp": 520, "torque": 2400, "gears": 12, "mass_t": 9.4, "max_load_t": 33, "tank_l": 728, "cons_l100": 48.4, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 65, "price": 100000, "level": 8, "art": {"w": 1024, "h": 505, "arches": [112.7, 312.9, 870.0], "rear": 212.8, "front": 870.0, "cy": 486.1, "r": 81.2, "stack": [474, 11], "roof": [727, 30], "xl": 0, "xr": 1023, "head": [1012, 331]}},
	{"id": "kroner_w540", "name": "Kroner W540", "cls": "morro", "cls_name": "Morro largo", "axles": 3, "drive": "6x4", "hp": 550, "torque": 2550, "gears": 12, "mass_t": 9.6, "max_load_t": 35, "tank_l": 771, "cons_l100": 50.8, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 69, "price": 110000, "level": 9, "art": {"w": 1024, "h": 515, "arches": [110.7, 291.4, 894.8], "rear": 201.0, "front": 894.8, "cy": 480.9, "r": 69.0, "stack": [721, 41], "roof": [743, 148], "xl": 0, "xr": 1023, "head": [1013, 349]}},
	{"id": "ventisca_p560", "name": "Ventisca P560", "cls": "morro", "cls_name": "Morro largo", "axles": 3, "drive": "6x4", "hp": 570, "torque": 2600, "gears": 12, "mass_t": 9.9, "max_load_t": 37, "tank_l": 814, "cons_l100": 52.6, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 72, "price": 120000, "level": 10, "art": {"w": 1024, "h": 518, "arches": [123.6, 344.0, 873.0], "rear": 233.8, "front": 873.0, "cy": 499.9, "r": 84.5, "stack": [498, 15], "roof": [710, 20], "xl": 0, "xr": 1023, "head": [1008, 339]}},
	{"id": "iberus_k590", "name": "Iberus K590", "cls": "morro", "cls_name": "Morro largo", "axles": 3, "drive": "6x4", "hp": 600, "torque": 2750, "gears": 12, "mass_t": 10.2, "max_load_t": 38, "tank_l": 857, "cons_l100": 55.1, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 76, "price": 130000, "level": 11, "art": {"w": 1024, "h": 500, "arches": [104.7, 256.9, 902.4], "rear": 180.8, "front": 902.4, "cy": 479.4, "r": 58.1, "stack": [597, 10], "roof": [774, 190], "xl": 0, "xr": 1023, "head": [1013, 369]}},
	{"id": "halcon_c620", "name": "Halcón C620", "cls": "morro", "cls_name": "Morro largo", "axles": 3, "drive": "6x4", "hp": 620, "torque": 2850, "gears": 12, "mass_t": 10.5, "max_load_t": 40, "tank_l": 900, "cons_l100": 56.9, "vmax": 90, "susp_min": 30, "susp_max": 60, "durability": 80, "price": 140000, "level": 12, "art": {"w": 1024, "h": 523, "arches": [111.0, 282.9, 884.4], "rear": 196.9, "front": 884.4, "cy": 499.6, "r": 68.5, "stack": [717, 54], "roof": [733, 173], "xl": 0, "xr": 1023, "head": [1016, 369]}},
	{"id": "atlas_o400", "name": "Atlas O400", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 2, "drive": "4x4", "hp": 400, "torque": 1850, "gears": 10, "mass_t": 9.0, "max_load_t": 22, "tank_l": 500, "cons_l100": 39.4, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 70, "price": 80000, "level": 6, "art": {"w": 1024, "h": 517, "arches": [181.9, 767.4], "rear": 181.9, "front": 767.4, "cy": 503.7, "r": 106.9, "stack": [561, 43], "roof": [689, 0], "xl": 0, "xr": 1023, "head": [1022, 300]}},
	{"id": "castor_o420", "name": "Castor O420", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 3, "drive": "6x6", "hp": 420, "torque": 1950, "gears": 10, "mass_t": 9.3, "max_load_t": 23, "tank_l": 533, "cons_l100": 41.2, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 72, "price": 89000, "level": 7, "art": {"w": 1024, "h": 421, "arches": [134.1, 344.0, 848.3], "rear": 239.1, "front": 848.3, "cy": 402.3, "r": 89.2, "stack": [513, 8], "roof": [717, 32], "xl": 0, "xr": 1023, "head": [1020, 232]}},
	{"id": "kroner_o440", "name": "Kroner O440", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 3, "drive": "6x6", "hp": 440, "torque": 2000, "gears": 10, "mass_t": 9.7, "max_load_t": 25, "tank_l": 566, "cons_l100": 43.1, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 75, "price": 98000, "level": 8, "art": {"w": 1024, "h": 451, "arches": [122.5, 328.2, 836.4], "rear": 225.3, "front": 836.4, "cy": 433.3, "r": 76.0, "stack": [490, 9], "roof": [676, 72], "xl": 0, "xr": 1023, "head": [985, 288]}},
	{"id": "nordhal_o460", "name": "Nordhal O460", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 3, "drive": "6x6", "hp": 470, "torque": 2150, "gears": 10, "mass_t": 10.0, "max_load_t": 26, "tank_l": 600, "cons_l100": 45.6, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 78, "price": 106500, "level": 9, "art": {"w": 1024, "h": 537, "arches": [146.6, 360.0, 814.5], "rear": 253.3, "front": 814.5, "cy": 469.6, "r": 90.9, "stack": [627, 24], "roof": [789, 0], "xl": 0, "xr": 1023, "head": [1010, 296]}},
	{"id": "bravia_o480", "name": "Bravia O480", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 2, "drive": "4x4", "hp": 490, "torque": 2250, "gears": 10, "mass_t": 10.3, "max_load_t": 27, "tank_l": 633, "cons_l100": 47.4, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 81, "price": 115500, "level": 10, "art": {"w": 1024, "h": 558, "arches": [150.2, 812.2], "rear": 150.2, "front": 812.2, "cy": 504.5, "r": 92.7, "stack": null, "roof": [715, 1], "xl": 0, "xr": 1023, "head": [1022, 328]}},
	{"id": "iberus_o500", "name": "Iberus O500", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 3, "drive": "6x6", "hp": 510, "torque": 2350, "gears": 12, "mass_t": 10.7, "max_load_t": 29, "tank_l": 666, "cons_l100": 49.3, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 83, "price": 124500, "level": 10, "art": {"w": 1024, "h": 471, "arches": [113.5, 325.6, 837.4], "rear": 219.5, "front": 837.4, "cy": 439.4, "r": 80.5, "stack": [490, 15], "roof": [705, 0], "xl": 0, "xr": 1023, "head": [1001, 286]}},
	{"id": "halcon_o520", "name": "Halcón O520", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 3, "drive": "6x6", "hp": 530, "torque": 2450, "gears": 12, "mass_t": 11.0, "max_load_t": 30, "tank_l": 700, "cons_l100": 51.1, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 86, "price": 133500, "level": 11, "art": {"w": 1024, "h": 454, "arches": [124.9, 319.8, 808.0], "rear": 222.3, "front": 808.0, "cy": 422.8, "r": 82.2, "stack": [497, 11], "roof": [667, 20], "xl": 0, "xr": 1023, "head": [997, 266]}},
	{"id": "ventisca_o540", "name": "Ventisca O540", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 3, "drive": "6x6", "hp": 560, "torque": 2600, "gears": 12, "mass_t": 11.3, "max_load_t": 31, "tank_l": 733, "cons_l100": 53.6, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 89, "price": 142000, "level": 12, "art": {"w": 1024, "h": 502, "arches": [124.7, 337.5, 831.1], "rear": 231.1, "front": 831.1, "cy": 455.6, "r": 81.6, "stack": [429, 35], "roof": [731, 1], "xl": 1, "xr": 1023, "head": [1015, 300]}},
	{"id": "atlas_o570", "name": "Atlas O570", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 3, "drive": "6x6", "hp": 580, "torque": 2650, "gears": 12, "mass_t": 11.7, "max_load_t": 33, "tank_l": 766, "cons_l100": 55.5, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 92, "price": 151000, "level": 13, "art": {"w": 1024, "h": 468, "arches": [133.2, 343.4, 858.9], "rear": 238.3, "front": 858.9, "cy": 447.3, "r": 77.5, "stack": [652, 10], "roof": [688, 77], "xl": 0, "xr": 1023, "head": [1018, 300]}},
	{"id": "castor_o600", "name": "Castor O600", "cls": "obra", "cls_name": "Todoterreno de obra", "axles": 3, "drive": "6x6", "hp": 600, "torque": 2750, "gears": 12, "mass_t": 12.0, "max_load_t": 34, "tank_l": 800, "cons_l100": 57.3, "vmax": 75, "susp_min": 34, "susp_max": 66, "durability": 95, "price": 160000, "level": 14, "art": {"w": 1024, "h": 481, "arches": [143.3, 349.9, 816.3], "rear": 246.6, "front": 816.3, "cy": 462.9, "r": 82.4, "stack": [564, 25], "roof": [738, 0], "xl": 0, "xr": 1023, "head": [1022, 306]}},
	{"id": "atlas_g600", "name": "Atlas G600", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x4", "hp": 600, "torque": 2750, "gears": 16, "mass_t": 11.0, "max_load_t": 40, "tank_l": 800, "cons_l100": 56.1, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 70, "price": 150000, "level": 10, "art": {"w": 1024, "h": 452, "arches": [105.3, 288.1, 736.5, 906.0], "rear": 196.7, "front": 821.2, "cy": 419.9, "r": 66.9, "stack": [697, 28], "roof": [697, 24], "xl": 0, "xr": 1023, "head": [1012, 292]}},
	{"id": "kroner_g620", "name": "Kroner G620", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x4", "hp": 620, "torque": 2850, "gears": 16, "mass_t": 11.6, "max_load_t": 44, "tank_l": 844, "cons_l100": 58.2, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 72, "price": 169000, "level": 11, "art": {"w": 1024, "h": 518, "arches": [139.9, 332.9, 638.5, 825.6], "rear": 236.4, "front": 732.1, "cy": 484.4, "r": 70.4, "stack": [601, 64], "roof": [693, 27], "xl": 0, "xr": 1023, "head": [1019, 350]}},
	{"id": "halcon_g640", "name": "Halcón G640", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 3, "drive": "6x6", "hp": 640, "torque": 2950, "gears": 16, "mass_t": 12.1, "max_load_t": 49, "tank_l": 888, "cons_l100": 60.2, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 75, "price": 188000, "level": 12, "art": {"w": 1024, "h": 562, "arches": [134.3, 359.7, 790.0], "rear": 247.0, "front": 790.0, "cy": 508.4, "r": 85.1, "stack": [617, 47], "roof": [737, 30], "xl": 0, "xr": 1023, "head": [1016, 346]}},
	{"id": "nordhal_g660", "name": "Nordhal G660", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x4", "hp": 660, "torque": 3050, "gears": 16, "mass_t": 12.7, "max_load_t": 53, "tank_l": 933, "cons_l100": 62.4, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 78, "price": 206500, "level": 13, "art": {"w": 1024, "h": 541, "arches": [127.1, 299.9, 654.5, 822.9], "rear": 213.5, "front": 738.7, "cy": 509.4, "r": 68.3, "stack": null, "roof": [768, 7], "xl": 0, "xr": 1022, "head": [1021, 379]}},
	{"id": "bravia_g680", "name": "Bravia G680", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x8", "hp": 680, "torque": 3150, "gears": 16, "mass_t": 13.2, "max_load_t": 58, "tank_l": 977, "cons_l100": 64.4, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 81, "price": 225500, "level": 14, "art": {"w": 1024, "h": 459, "arches": [129.4, 309.1, 618.9, 813.3], "rear": 219.2, "front": 716.1, "cy": 431.5, "r": 77.8, "stack": [595, 4], "roof": [595, 0], "xl": 0, "xr": 1023, "head": [1017, 283]}},
	{"id": "iberus_g700", "name": "Iberus G700", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x4", "hp": 700, "torque": 3200, "gears": 16, "mass_t": 13.8, "max_load_t": 62, "tank_l": 1022, "cons_l100": 66.6, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 83, "price": 244500, "level": 16, "art": {"w": 1024, "h": 485, "arches": [92.8, 253.7, 769.4, 925.6], "rear": 173.2, "front": 847.5, "cy": 456.6, "r": 63.9, "stack": [526, 14], "roof": [706, 171], "xl": 0, "xr": 1023, "head": [1006, 335]}},
	{"id": "ventisca_g720", "name": "Ventisca G720", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x4", "hp": 720, "torque": 3300, "gears": 16, "mass_t": 14.3, "max_load_t": 67, "tank_l": 1066, "cons_l100": 68.6, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 86, "price": 263500, "level": 17, "art": {"w": 1024, "h": 530, "arches": [123.7, 303.2, 647.9, 839.9], "rear": 213.4, "front": 743.9, "cy": 484.5, "r": 69.5, "stack": [662, 34], "roof": [659, 29], "xl": 0, "xr": 1023, "head": [1017, 352]}},
	{"id": "castor_g740", "name": "Castor G740", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x8", "hp": 740, "torque": 3400, "gears": 16, "mass_t": 14.9, "max_load_t": 71, "tank_l": 1111, "cons_l100": 70.7, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 89, "price": 282000, "level": 18, "art": {"w": 1024, "h": 421, "arches": [124.7, 295.6, 706.0, 870.6], "rear": 210.2, "front": 788.3, "cy": 400.5, "r": 69.3, "stack": [755, 45], "roof": [755, 41], "xl": 0, "xr": 1023, "head": [1016, 268]}},
	{"id": "kroner_g760", "name": "Kroner G760", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x4", "hp": 760, "torque": 3500, "gears": 16, "mass_t": 15.4, "max_load_t": 76, "tank_l": 1155, "cons_l100": 72.8, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 92, "price": 301000, "level": 19, "art": {"w": 1024, "h": 541, "arches": [123.5, 307.8, 637.3, 844.2], "rear": 215.6, "front": 740.8, "cy": 501.1, "r": 71.8, "stack": null, "roof": [631, 8], "xl": 0, "xr": 1023, "head": [1019, 364]}},
	{"id": "atlas_titan780", "name": "Atlas Titán 780", "cls": "especial", "cls_name": "Gran tonelaje", "axles": 4, "drive": "8x8", "hp": 780, "torque": 3600, "gears": 16, "mass_t": 16.0, "max_load_t": 80, "tank_l": 1200, "cons_l100": 74.9, "vmax": 80, "susp_min": 30, "susp_max": 60, "durability": 95, "price": 320000, "level": 20, "art": {"w": 1024, "h": 478, "arches": [96.3, 265.0, 752.4, 909.3], "rear": 180.6, "front": 830.8, "cy": 445.3, "r": 59.1, "stack": [692, 44], "roof": [702, 133], "xl": 0, "xr": 1023, "head": [1016, 333]}},
]

static var _by_id := {}

static func get_spec(id: String) -> Dictionary:
	if _by_id.is_empty():
		for t in TRUCKS:
			_by_id[t.id] = t
	return _by_id.get(id, TRUCKS[0])

static func texture(spec: Dictionary) -> Texture2D:
	return load(ART_DIR + spec.id + ".webp")

## Radio de la rueda dibujada respecto al paso de rueda (la goma llena el hueco con un poco de aire).
const WHEEL_FILL := 0.93
static var _previews := {}

## Imagen del camión CON ruedas (para menús): el sprite no las trae, se pintan en cada paso de rueda.
static func preview(spec: Dictionary) -> Texture2D:
	if _previews.has(spec.id):
		return _previews[spec.id]
	var img: Image = texture(spec).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var a: Dictionary = spec.art
	var r: float = float(a.r) * WHEEL_FILL
	var bottom := int(ceil(float(a.cy) + r)) + 2
	if bottom > img.get_height():
		var big := Image.create(img.get_width(), bottom, false, Image.FORMAT_RGBA8)
		big.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		img = big
	var wheel: Image = (load("res://art/wheel.png") as Texture2D).get_image()
	if wheel.is_compressed():
		wheel.decompress()
	wheel.convert(Image.FORMAT_RGBA8)
	var d := int(round(r * 2.0))
	wheel.resize(d, d, Image.INTERPOLATE_LANCZOS)
	# Ruedas detrás de la carrocería: se pintan en una capa y el camión encima
	var under := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for x in a.arches:
		under.blend_rect(wheel, Rect2i(0, 0, d, d), Vector2i(int(round(float(x) - r)), int(round(float(a.cy) - r))))
	under.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	var t := ImageTexture.create_from_image(under)
	_previews[spec.id] = t
	return t

static func wheelbase(spec: Dictionary) -> float:
	var a: Dictionary = spec.art
	return (a.front - a.rear) * ARCH_R_GAME / a.r

static func scale_of(spec: Dictionary) -> float:
	return ARCH_R_GAME / spec.art.r

static func upgrade_cost(spec: Dictionary, upgrade_id: String, to_level: int) -> int:
	var f: float = UPGRADE_COST[clampi(to_level - 1, 0, 2)]
	var k := 1.0
	match upgrade_id:
		"motor": k = 1.4
		"caja": k = 1.0
		"neumaticos": k = 0.6
		"suspension": k = 0.8
		"frenos": k = 0.7
		"deposito": k = 0.4
		"chasis": k = 0.9
	return int(maxf(800.0, round(spec.price * f * k / 100.0) * 100.0))

## Ficha final con las mejoras instaladas.
static func effective_stats(spec: Dictionary, up: Dictionary) -> Dictionary:
	var lv := func(k: String) -> int: return int(up.get(k, 0))
	var s := {}
	s.hp = int(spec.hp * (1.0 + 0.07 * lv.call("motor")))
	s.torque = int(spec.torque * (1.0 + 0.07 * lv.call("motor")))
	s.gears = spec.gears
	s.shift_time = 0.42 * (1.0 - 0.15 * lv.call("caja"))
	s.retarder = 1.0 + 0.25 * lv.call("caja")
	s.grip = 1.4 + 0.12 * lv.call("neumaticos")
	s.susp_min = maxf(28.0, spec.susp_min - lv.call("suspension"))
	s.susp_max = minf(66.0, spec.susp_max + 3.0 * lv.call("suspension"))
	s.brake = 1.0 + 0.1 * lv.call("frenos")
	s.tank_l = int(spec.tank_l * (1.0 + 0.2 * lv.call("deposito")))
	s.durability = mini(100, spec.durability + 8 * lv.call("chasis"))
	s.damage_mult = (1.0 - 0.15 * lv.call("chasis")) * lerpf(1.3, 0.7, spec.durability / 100.0)
	s.max_load_t = spec.max_load_t
	s.mass_t = spec.mass_t
	s.cons_l100 = spec.cons_l100
	s.vmax = spec.vmax
	s.drive = spec.drive
	return s

## Puede subir por encima de la "suspensión alta" (54 px) que piden los montículos.
static func can_go_high(st: Dictionary) -> bool:
	return st.susp_max >= 56.0

static func can_go_low(st: Dictionary) -> bool:
	return st.susp_min <= 36.0

## Altura del techo dibujado de la cabina sobre el suelo (px) con la suspensión `susp`
## (la colisión de la cabina se ajusta a este mismo techo: lo que se ve es lo que choca).
static func cab_height(spec: Dictionary, susp: float = 46.0) -> float:
	var a: Dictionary = spec.art
	var k := scale_of(spec)
	var roof_local: float = ARCH_CY_GAME - float(a.cy) * k + float(a.roof[1]) * k
	return 61.7 - roof_local + (susp - 46.0)

## ¿Cabe bajo el puente de gálibo bajando la suspensión al mínimo?
static func fits_bridge(spec: Dictionary, st: Dictionary) -> bool:
	return cab_height(spec, maxf(float(st.susp_min), Truck.SUSP_LOW_MIN)) < RoadObstacles.BRIDGE_CLEAR - 2.0

static func is_awd(spec: Dictionary) -> bool:
	return not (spec.drive in ["4x2", "6x4", "8x4"])

## Relaciones de la caja: [R, N, 1ª ... última]. 12 marchas = la caja original.
static func gear_set(n: int) -> Array:
	if n == 12:
		return Truck.GEARS.duplicate()
	var first := 11.0 if n >= 16 else 7.9
	var top := 0.70 if n < 16 else 0.62
	var arr := [-9.5 if n >= 16 else -7.2, 0.0]
	for i in n:
		arr.append(snappedf(first * pow(top / first, float(i) / (n - 1)), 0.01))
	return arr
