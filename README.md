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

## Licence

[MIT](LICENSE)
