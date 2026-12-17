# Caught on Camera

Jeu Roblox d'horreur en found footage (caméscope VHS, jusqu'à 10 joueurs).
Place Roblox : « Attrapé par la caméra » (placeId 110793945857727).

Ce dépôt contient **les scripts Luau du jeu**, exportés depuis Roblox Studio.
Les modèles 3D, sons et maps restent dans le fichier de place Roblox.

## Organisation

Les dossiers reprennent l'arborescence de Studio :

| Dossier | Contenu |
|---|---|
| `src/ServerScriptService` | Logique serveur : parties (PartyService), maps (MapService), monstre (FacelessAI), eau, fin des Catacombes |
| `src/StarterPlayer/StarterPlayerScripts` | Côté joueur : interface du lobby, caméra, lampe torche, course, ambiance sonore, passage à quatre pattes, mort |
| `src/ReplicatedStorage/Shared` | Modules partagés : effets caméra VHS, langues, qualité graphique, config des maps |
| `src/ReplicatedFirst` | Écran de chargement |
| `src/ServerStorage/Tools` | Outils de construction utilisés dans Studio (Catacombes, hôpital, lobby) |

Extensions (convention Rojo) : `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript.
