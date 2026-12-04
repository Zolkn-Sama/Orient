# Orient

App de suivi d'habitudes pour **Mac, iPhone et iPad**, avec Max, un ourson qui t'accompagne au quotidien.

- Habitudes avec jours, objectifs quotidiens, rappels à l'heure choisie (écrits par Max) et dossiers
- Séries 🔥 avec paliers de flammes, gels ❄️ automatiques, niveaux et XP
- Check d'humeur avec Max, vues Aujourd'hui, Semaine et Tableau de bord
- Widgets interactifs (bureau, écran d'accueil, écran verrouillé de l'iPhone), barre des menus sur Mac

## Installer

Orient se compile depuis les sources (pas de version téléchargeable signée pour tout le monde :
cela demanderait un certificat *Developer ID* et la notarisation Apple).

## Compiler depuis les sources

Prérequis : Xcode 26, un compte Apple configuré dans Xcode (Réglages → Comptes).

```sh
./scripts/install.sh               # compile et installe dans /Applications (+ widgets)
./scripts/install-ios.sh           # compile et installe sur l'iPhone appairé
./scripts/setup-auto-update.sh     # réinstalle automatiquement à chaque push sur main
./scripts/release.sh --dmg-only    # crée un DMG dans dist/ (ne s'ouvre que sur les Mac de ton équipe)
```

Les poses et répliques de Max sont dans `Orient/Max/`. Elles sont générées par
`./scripts/prepare-max.sh --force` à partir de la planche `RelaxMax.png` et de `RépliqueMax.txt`
(non versionnées) placées à la racine.

### Utiliser ta propre équipe de signature

Le projet est configuré pour l'équipe de l'auteur. Pour compiler avec ton compte, ouvre
`Orient.xcodeproj`, puis dans **Signing & Capabilities** choisis ta **Team** pour les cibles
`Orient` et `OrientWidgetExtension`, et remplace l'App Group `group.Zolkn-sama.Orient`
(dans `Config/*.entitlements` et `Shared/SharedStore.swift`) par un identifiant à toi.

## Installer sur un autre Mac (compte Apple gratuit)

Avec un compte gratuit, une app ne s'ouvre que sur un Mac où Xcode l'a compilée lui-même.
Sur le Mac à équiper, une seule fois :

1. Installer **Xcode** depuis l'App Store, l'ouvrir une fois et accepter la licence.
2. Xcode → Réglages → **Comptes** → **+** → se connecter avec **le même identifiant Apple**
   que celui qui développe Orient (le Mac est alors ajouté automatiquement à l'équipe).
3. Dans le Terminal :
   ```sh
   git clone https://github.com/Zolkn-Sama/Orient.git ~/Orient
   ~/Orient/scripts/setup-auto-update.sh
   ```

Orient s'installe dans `/Applications` en quelques minutes, puis se met à jour tout seul à chaque
push et se renouvelle chaque semaine (le profil gratuit expire au bout de 7 jours).

## Installer sur iPhone sans Mac ni licence (SideStore / AltStore)

Chaque push sur `main` construit automatiquement l'app iPhone (`Orient.ipa`, non signée) et la publie
dans les [Releases](../../releases) avec une **source** SideStore / AltStore. Ces apps gratuites installent
Orient avec **ton propre identifiant Apple gratuit** et la **renouvellent toutes seules tous les 7 jours**.

Source à ajouter :

```
https://github.com/Zolkn-Sama/Orient/releases/latest/download/altstore-source.json
```

**Option A : SideStore** (aucun ordinateur nécessaire après l'installation)
1. Installe SideStore en suivant le guide officiel : <https://docs.sidestore.io> (une seule fois,
   avec un ordinateur, pour créer le fichier d'appairage).
2. Dans SideStore : **Sources** → **+** → colle l'adresse ci-dessus → installe **Orient**.
3. SideStore renouvelle Orient en Wi-Fi, directement depuis l'iPhone, et propose les mises à jour.

**Option B : AltStore** (renouvellement via le Mac)
1. Installe **AltServer** sur le Mac : <https://altstore.io>, puis AltStore sur l'iPhone depuis AltServer.
2. Dans AltStore : **Sources** → **+** → colle l'adresse ci-dessus → installe **Orient**.
3. Tant qu'AltServer tourne sur le Mac et que l'iPhone est sur le même Wi-Fi, les apps sont renouvelées
   automatiquement.

Ensuite : autorise les notifications, puis ajoute les widgets (écran d'accueil : appui long → Modifier →
Ajouter des widgets → Orient ; écran verrouillé : appui long → Personnaliser).

Limites du compte Apple gratuit : 3 apps installées de cette façon (SideStore/AltStore compte pour une),
et pas de synchronisation iCloud avec le Mac.

## Installer sur iPhone avec Xcode (compte Apple gratuit)

Prérequis : un Mac avec Xcode configuré (voir plus haut) et un iPhone sous iOS 17 ou plus récent.

1. **Plateforme iOS dans Xcode** (environ 8 Go, une seule fois) : Xcode → Réglages → **Components** → iOS,
   ou dans le Terminal : `xcodebuild -downloadPlatform iOS`.
2. **Brancher l'iPhone** au Mac en câble, le déverrouiller et toucher **Faire confiance**.
3. **Mode développeur** sur l'iPhone : Réglages → Confidentialité et sécurité → **Mode développeur** →
   activer, puis redémarrer et confirmer. L'option n'apparaît qu'après avoir branché l'iPhone à Xcode.
4. Dans Xcode → Window → **Devices and Simulators**, attendre que l'iPhone soit prêt, puis cocher
   **Connect via network** pour pouvoir le mettre à jour en Wi-Fi, sans câble.
5. Installer Orient :
   ```sh
   ./scripts/install-ios.sh
   ```
   (ou dans Xcode : choisir la cible **Orient** et ton iPhone en haut de la fenêtre, puis ⌘R).
6. **Premier lancement** : sur l'iPhone, Réglages → Général → **VPN et gestion de l'appareil** →
   ton compte « Apple Development » → **Faire confiance**. Ensuite, autorise les notifications.
7. **Widgets** :
   - écran d'accueil : appui long → **Modifier** → **Ajouter des widgets** → Orient ;
   - écran verrouillé : appui long sur l'écran verrouillé → **Personnaliser** → zone des widgets → Orient
     (la prochaine habitude se valide d'un tap, sans déverrouiller).

À savoir avec un compte gratuit :

- l'app installée **expire au bout de 7 jours**. Si la mise à jour automatique est active
  (`./scripts/setup-auto-update.sh`), elle réinstalle l'app chaque semaine et après chaque push,
  tant que l'iPhone est sur le même Wi-Fi que le Mac allumé ; sinon, relance `./scripts/install-ios.sh` ;
- un compte gratuit est limité à 3 apps installées de cette façon par appareil ;
- les données de l'iPhone et du Mac ne sont **pas synchronisées** (la synchro iCloud demande
  l'Apple Developer Program payant).

## Synchroniser le Mac et l'iPhone

Orient se synchronise **directement entre tes appareils**, en Bluetooth ou en Wi-Fi local : pas de
serveur, pas de compte, pas d'iCloud, et les échanges sont chiffrés.

1. Ouvre Orient sur les deux appareils, proches l'un de l'autre.
2. Sur le premier : **Réglages → Synchronisation → Afficher un code d'appairage**.
3. Sur le second : **Réglages → Synchronisation → Entrer un code**, choisis l'appareil, saisis le code.

C'est tout : ensuite, dès que l'app est ouverte sur les deux appareils à proximité, ils échangent leurs
données automatiquement (et à chaque modification). On peut ajouter d'autres appareils de la même façon.
Si un appareil a été modifié loin de l'autre, tout est fusionné à la prochaine rencontre : pour chaque
journée et chaque réglage, la modification la plus récente l'emporte.

## Licence

[MIT](LICENSE)
