class_name CustomerMarker
extends Node2D

## Client a livrer : position et etat. Il ne se dessine pas, c'est
## View3D/CustomerMarker3D qui l'affiche.

var done := false
# Fragile ou geant : a porter a pied, pas de lancer
var on_foot := false
