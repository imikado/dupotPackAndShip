extends RefCounted

## Couleurs des feux, lues par View3D/TrafficLights3D (l'etat vient de
## City.light_state).

const DARK := Color(0.08, 0.08, 0.1)
# Poteau et potence
const METAL := Color(0.5, 0.52, 0.58)
# Dessus du boitier et visieres des lampes
const ROOF := Color(0.68, 0.5, 0.1)
const VISOR := Color(0.24, 0.24, 0.29)
# Ordre de City.LightState : rouge, orange, vert
const LAMPS: Array[Color] = [Color(1.0, 0.2, 0.15), Color(1.0, 0.65, 0.05), Color(0.2, 1.0, 0.35)]
