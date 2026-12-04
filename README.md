# Orient

App de suivi d'habitudes pour **Mac, iPhone et iPad**, avec Max, un ourson qui t'accompagne au quotidien.

- Habitudes avec jours, objectifs quotidiens, rappels à l'heure choisie (écrits par Max) et dossiers
- Séries 🔥 avec paliers de flammes, gels ❄️ automatiques, niveaux et XP
- Check d'humeur avec Max, vues Aujourd'hui, Semaine et Tableau de bord
- Widgets interactifs (bureau, écran d'accueil, écran verrouillé de l'iPhone), barre des menus sur Mac

## Télécharger (Mac)

1. Va dans **[Releases](../../releases)** et télécharge le dernier `Orient-….dmg`.
2. Ouvre le DMG et glisse **Orient** dans **Applications**.
3. Premier lancement : si macOS bloque l'ouverture, va dans **Réglages Système → Confidentialité et sécurité** et clique sur **Ouvrir quand même**.

> L'app est signée avec un certificat de développement : elle ne s'ouvre que sur les Mac enregistrés
> dans l'équipe de développement. Une distribution à tout le monde demande un certificat
> *Developer ID* et la notarisation Apple (Apple Developer Program).

## Compiler depuis les sources

Prérequis : Xcode 26, un compte Apple configuré dans Xcode (Réglages → Comptes).

```sh
./scripts/install.sh               # compile et installe dans /Applications (+ widgets)
./scripts/install-ios.sh           # compile et installe sur l'iPhone appairé
./scripts/setup-auto-update.sh     # réinstalle automatiquement à chaque push sur main
./scripts/release.sh               # crée le DMG et le publie dans une Release GitHub
```

Les illustrations et répliques de Max (`RelaxMax.png`, `RépliqueMax.txt`) sont privées et ne sont pas
versionnées : sans elles, l'app affiche un ourson 🧸 et des répliques par défaut.
