# HabitPlanner — Spécification du projet

> Document de référence pour Claude Code. Lis-le entièrement avant toute modification.
> Avance jalon par jalon (voir « Plan de développement »), et coche les cases au fur et à mesure.

## 1. Objectif

Application macOS de suivi d'habitudes qui remplace les tâches quotidiennes et les rappels :
- des **widgets de bureau interactifs** pour cocher ses activités sans ouvrir l'app ;
- des **séries** (jours consécutifs réussis, 🔥) ;
- des **rappels à heure choisie** pour chaque activité, avec possibilité de cocher depuis la notification.

## 2. Stack technique

- **Plateforme** : macOS 14 (Sonoma) minimum
- **Langage** : Swift 5.10+ / Swift 6, SwiftUI
- **Données** : SwiftData, stockées dans un **App Group** partagé
- **Widgets** : WidgetKit + App Intents (widgets interactifs)
- **Rappels** : UserNotifications (UNUserNotificationCenter)
- **Aucune dépendance externe** (pas de SPM tiers sans validation)

## 3. Structure du projet

```
HabitPlanner/
├── HabitPlanner/                 # Cible app
│   ├── HabitPlannerApp.swift
│   ├── Views/
│   │   ├── ContentView.swift
│   │   ├── HabitRowView.swift
│   │   └── HabitEditorView.swift # création / édition + horaires de rappel
│   └── Services/
│       ├── ReminderScheduler.swift
│       └── NotificationDelegate.swift
├── HabitWidget/                  # Cible Widget Extension
│   ├── HabitWidget.swift
│   ├── Provider.swift
│   └── HabitWidgetView.swift
├── Shared/                       # Cochés pour LES DEUX cibles
│   ├── Habit.swift
│   ├── SharedStore.swift
│   └── ToggleHabitIntent.swift
├── CLAUDE.md
└── projet.md
```

**Règle** : tout fichier dans `Shared/` doit avoir la Target Membership app **et** widget.

## 4. Configuration (Signing & Capabilities)

- [x] App Group `group.Zolkn-sama.Orient` sur **les deux** cibles (même identifiant, voir `Config/*.entitlements`)
- [x] App Sandbox activé sur les deux cibles
- [x] L'identifiant d'App Group est défini **une seule fois** dans `SharedStore.appGroup`

## 5. Modèle de données

### Habit (`@Model`)

| Propriété | Type | Description |
|---|---|---|
| `id` | `UUID` (unique) | Identifiant stable, utilisé par les intents et les notifications |
| `name` | `String` | Nom de l'activité |
| `symbol` | `String` | SF Symbol |
| `colorHex` | `String` | Couleur d'accent |
| `weekdays` | `[Int]` | Jours actifs (1 = dimanche … 7 = samedi, convention `Calendar`). Vide = tous les jours |
| `reminderTimes` | `[ReminderTime]` | Horaires de rappel (0 à N) |
| `remindersEnabled` | `Bool` | Interrupteur global des rappels de l'habitude |
| `completions` | `[Date]` | Dates où l'habitude a été faite |
| `createdAt` | `Date` | Pour le tri |

### ReminderTime (`Codable`, `Hashable`)

```swift
struct ReminderTime: Codable, Hashable, Identifiable {
    var id = UUID()
    var hour: Int      // 0–23
    var minute: Int    // 0–59
}
```

### Méthodes attendues sur Habit

- `isScheduled(on: Date) -> Bool` : l'habitude est-elle prévue ce jour-là (selon `weekdays`)
- `isDone(on: Date) -> Bool`
- `toggle(on: Date)`
- `streak: Int` : jours **prévus** consécutifs réussis ; un jour non prévu ne casse pas la série ; si aujourd'hui n'est pas encore coché, la série d'hier reste valable.

Toutes les propriétés SwiftData ont une **valeur par défaut** (compatibilité future avec CloudKit).

## 6. Fonctionnalités

### 6.1 App principale
- Liste des habitudes du jour, avec case à cocher, nom, symbole et série 🔥
- Création / édition dans une feuille `HabitEditorView` :
  - nom, symbole, couleur
  - jours de la semaine (boutons L M M J V S D)
  - **liste d'horaires de rappel** : ajouter / supprimer plusieurs heures avec un `DatePicker(.hourAndMinute)`
  - interrupteur « Rappels activés »
- Suppression par menu contextuel (annule aussi ses notifications)
- Après **toute** modification : `try context.save()`, puis `WidgetCenter.shared.reloadAllTimelines()` et `ReminderScheduler.reschedule(...)`

### 6.2 Widgets
- Tailles : small (3 habitudes), medium (4), large (8)
- Affiche uniquement les habitudes **prévues aujourd'hui**
- Bouton interactif `Button(intent: ToggleHabitIntent(...))` pour cocher / décocher
- En-tête : « Aujourd'hui » + progression `x/y`
- Timeline rafraîchie à minuit (`.after(minuitSuivant)`)
- Bonus : widget large « historique » (grille des 12 dernières semaines, style GitHub)

### 6.3 Rappels des activités à heure choisie ⏰

**Comportement voulu**
- Chaque habitude peut avoir un ou plusieurs horaires de rappel.
- Un rappel n'est envoyé que les **jours où l'habitude est prévue**.
- Si l'habitude est **déjà cochée**, les rappels restants de la journée ne doivent **pas** sonner.
- La notification propose deux actions :
  - **« Fait ✓ »** : coche l'habitude sans ouvrir l'app, puis recharge les widgets
  - **« Plus tard (15 min) »** : reprogramme une notification unique 15 minutes plus tard
- Cliquer sur la notification ouvre l'app.

**Stratégie technique (`ReminderScheduler`)**
- Ne **pas** utiliser de déclencheurs répétitifs (`repeats: true`) : ils ne permettent pas de sauter un jour déjà validé.
- Programmer à la place des notifications **ponctuelles** pour les **7 prochains jours** (`UNCalendarNotificationTrigger` avec année/mois/jour/heure/minute, `repeats: false`).
- Identifiant : `"\(habit.id)|\(yyyy-MM-dd)|\(HH:mm)"` pour pouvoir annuler précisément.
- Ne pas programmer les créneaux du jour si l'habitude est déjà faite, ni les créneaux déjà passés.
- Respecter la limite de **64 notifications en attente** : trier tous les créneaux par date et ne garder que les 64 plus proches.
- `reschedule(habits:)` = tout annuler (`removeAllPendingNotificationRequests`) puis tout reprogrammer. Appeler :
  - au lancement de l'app ;
  - après création / édition / suppression / cochage d'une habitude ;
  - quand l'app revient au premier plan.
- Quand une habitude est cochée (app, widget **ou** notification), supprimer ses notifications **restantes du jour** (`removePendingNotificationRequests` avec les identifiants du jour).
- Catégorie de notification `HABIT_REMINDER` avec les actions `DONE` et `SNOOZE`, enregistrée au lancement via `setNotificationCategories`.
- `userInfo` de la notification : `["habitID": uuidString]`.

**NotificationDelegate**
- Classe conforme à `UNUserNotificationCenterDelegate`, assignée au lancement de l'app.
- `willPresent` : afficher la bannière même si l'app est au premier plan (`[.banner, .sound]`).
- `didReceive` :
  - action `DONE` → récupérer l'habitude par `habitID`, `toggle()` seulement si elle n'est pas déjà faite, `save`, recharger les widgets, annuler les rappels restants du jour ;
  - action `SNOOZE` → nouvelle notification ponctuelle dans 15 minutes (`UNTimeIntervalNotificationTrigger(timeInterval: 900, repeats: false)`).

**Autorisation**
- Demander `[.alert, .sound, .badge]` au premier lancement.
- Si refusée : afficher un bandeau dans l'app avec un bouton qui ouvre les Réglages Système (`x-apple.systempreferences:com.apple.Notifications-Settings.extension`).

**Limite connue** : un cochage fait depuis le **widget** ne peut pas reprogrammer les notifications de façon fiable depuis l'extension. `ToggleHabitIntent` supprime directement les notifications restantes du jour de cette habitude (l'API `UNUserNotificationCenter.removePendingNotificationRequests` est disponible dans l'extension) ; le reschedule complet se fait au prochain lancement / retour au premier plan de l'app.

### 6.4 Séries, gels et personnalisation (v2)

- **Objectif quotidien** : `dailyTarget` (1 à 100) + `unit` (ex. « 8 verres »). `completions` contient une entrée par réalisation ; la journée est réussie quand `count(on:) >= dailyTarget`. Dans l'app et le widget, le bouton fait +1, puis remet à zéro une fois l'objectif atteint.
- **Gels automatiques ❄️** (`HabitSchedule.streakInfo`, règles `FreezeRules`) : l'historique est rejoué depuis la première réussite. Chaque habitude démarre avec 1 gel et en gagne 1 tous les N jours réussis d'affilée (N = 7 par défaut, réserve max = 2). Un jour **prévu** manqué (hors aujourd'hui) consomme un gel au lieu de casser la série. Le calcul est déterministe, sans état stocké.
- **Statistiques** : série actuelle, record, gels disponibles, jours sauvés, taux de réussite sur 30 j, paliers (3, 7, 14, 30, 60, 100, 200, 365 j), heatmap 20 semaines (`HabitDetailView`).
- **Jours parfaits ⭐️** : `DailySummary.perfectDayStreak` compte les jours où toutes les habitudes prévues sont faites. Une bannière et un son célèbrent la journée parfaite.
- **Réglages (⌘,)** : premier jour de la semaine, affichage des habitudes non prévues, célébration, couleur principale, paramètres des gels. Ils sont stockés dans les `UserDefaults` de l'App Group (`AppSettings`) pour que le widget les lise aussi.
- **Personnalisation d'une habitude** : couleur libre (`ColorPicker`), note, ordre manuel par glisser-déposer (`sortOrder`).
- **Installation** : `scripts/install.sh` compile en Release, installe dans `/Applications` et enregistre le widget. La galerie de widgets ignore souvent les builds lancés depuis DerivedData.

### 6.5 Tableau de bord, niveaux et accès rapide (v3)

- **Navigation** : barre latérale *Aujourd'hui* / *Semaine* / *Tableau de bord* (`ContentView`, `AppSection`, `SheetRouter`).
- **Semaine** (`WeekView`) : grille habitudes × 7 jours, navigation entre semaines, validation des jours passés, ❄️ sur les jours sauvés, taux par jour et par habitude, XP de la semaine.
- **Tableau de bord** (`DashboardView`, Swift Charts) : carte de niveau, indicateurs (réussite de la semaine et écart avec la précédente, jours parfaits, validations, record), réussite quotidienne sur 30 j (survol = détail), réussite par habitude, séries en cours, heatmap 20 semaines.
- **Niveaux** (`Progression`, calcul déterministe sur l'historique) : 10 XP par jour prévu réussi + bonus de continuité (+1 par jour de série, max +20), +50 XP par palier de série, +20 XP par journée parfaite. Le niveau L demande `50·(L−1)·L` XP cumulés. Titres : Débutant → Légende.
- **Ordre par heure** (`HabitOrdering`) : les habitudes à faire passent d'abord, triées par l'horaire de rappel le plus proche de l'heure actuelle ; viennent ensuite celles sans horaire, puis celles déjà faites. Ce tri s'applique au widget, à la barre des menus, au contrôle et à la vue Aujourd'hui (option).
- **Statut** (`HabitStatus`) : Validée / En retard (un horaire est passé) / À faire, affiché dans l'app et le widget (pastille sur la case).
- **Gels** : consommés uniquement au passage au jour suivant. Dans la journée, l'app indique « Un gel sera utilisé à minuit » ou « Série en jeu ce soir » (`HabitSchedule.todayRisk`).
- **Accès rapide** : `MenuBarExtra` (barre des menus), widget « Progression » (small), contrôle « Prochaine habitude » (`NextHabitControl`, Centre de contrôle, macOS 26+). macOS n'accepte pas de widgets tiers sur l'écran verrouillé ; seules les notifications de rappel (avec « Fait ✓ ») y apparaissent.
- **Widget timeline** : une entrée toutes les 30 min jusqu'à minuit, pour que l'ordre et les statuts suivent l'heure.

### 6.7 Max et dossiers (v4)

- **Max** (`Shared/MaxLines.swift`) écrit toutes ses répliques. Le tirage est stable sur la journée (graine jour + contexte) et le ton suit l'humeur du jour : doux pour 😢/😟, énergique pour 🙂/😄.
  - **Réponse à l'humeur** (`Shared/MaxMoodReply.swift`, contexte construit par `MaxContent.moodContext`) : **une seule phrase courte et souriante**, dans l'esprit de `RépliqueMax.txt` (Max propose avec « on »). Elle s'appuie sur la veille (habitude faite, manquée, gel) ou sur le programme du jour (prochaine habitude, la plus facile, meilleure série) ; une phrase tirée par jour parmi celles qui conviennent. **Règle de style : ≤ 70 caractères, une idée, ton qui suit l'humeur** (vérifié par les tests). Même règle pour les rappels et les commentaires de statistiques.
  - **Rappels** : les notifications sont écrites par Max (« Max · <habitude> ») avec l'heure choisie, la série en cours et un ton adapté à l'humeur. Un changement d'humeur reprogramme les rappels du jour.
  - Dans l'app, `MaxReminderLine` annonce le prochain rappel de la personne (« Dans 25 min : Lire »), un rappel passé, ou félicite quand tout est fait.
  - Commentaires de statistiques : bilan de la semaine (taux, écart, jours parfaits, humeur), tableau de bord (niveau, séries, 30 j, humeur), fiche d'habitude (gel ce soir, record, prochaine médaille).
  - `MaxSays` (avatar + bulle) sur Semaine, Tableau de bord, fiche d'habitude et barre des menus ; option dans Réglages.
- **Dossiers** (`HabitFolder`, `Habit.folderID`) : section « Dossiers » de la barre latérale (clic = filtre appliqué aux pages Aujourd'hui, Semaine et Tableau de bord ; clic droit = modifier/supprimer), choix dans l'éditeur, clic droit sur une habitude → « Déplacer vers ». Supprimer un dossier ne supprime pas ses habitudes.
- **Tri** (`HabitSortMode`) : heure la plus proche, manuel (glisser-déposer), nom, plus longue série ; option « Grouper par dossier ».

### 6.8 Verrou des jours passés et flammes (v5)

- **Verrou** (`Shared/DayLock.swift`) : seule la journée en cours se modifie. `AppModel.toggle/decrement/markComplete/reset` refusent toute autre date ; la vue Semaine affiche les jours passés en lecture seule (🔒) ; l'action « Fait ✓ » d'une notification d'un jour passé ne valide rien (jour lu dans l'identifiant du rappel). Le widget et le contrôle valident toujours « maintenant ».
- **Flammes** (`Shared/Flame.swift`) : aucune flamme sous 3 jours de série, puis Flamme (3+), Brasier (7+), Flamme bleue (14+), Flamme légendaire (30+). `FlameBadge` remplace l'ancien « 🔥 n » partout (app, widget, barre des menus). La fiche d'habitude montre le palier et la progression vers le suivant ; une bannière célèbre chaque nouveau palier.

### 6.9 iPhone et iPad (v6)

- Les cibles `Orient` et `OrientWidgetExtension` sont **multiplateformes** (`SUPPORTED_PLATFORMS = iphoneos iphonesimulator macosx`, iOS 17+). Entitlements iOS : `Config/*-iOS.entitlements` (App Group seul, pas de sandbox).
- Code propre à une plateforme isolé dans `Shared/Platform.swift` (`PlatformImage`, `Color.hexString`) et `Orient/Services/Feedback.swift` (son Mac / vibration iPhone, URL des réglages). La barre des menus et la fenêtre Réglages restent propres au Mac (`#if os(macOS)`).
- Interface : barre latérale sur Mac/iPad (taille régulière), **onglets sur iPhone** (Aujourd'hui, Semaine, Tableau de bord, Plus = niveau, dossiers, réglages) avec filtre de dossier dans la barre de navigation. Mises en page compactes : carte de Max sur deux rangées, grille de la semaine nom + 7 cases, tuiles 2×2, graphiques empilés.
- **Écran verrouillé iPhone** : `LockScreenWidget` (rectangulaire : prochaine habitude validable d'un tap ; circulaire : jauge x/y ; ligne).
- Installation : `scripts/install-ios.sh` (plateforme iOS d'Xcode requise + iPhone appairé). L'updater l'appelle après chaque mise à jour et chaque semaine (profil de développement gratuit valable 7 jours) si l'iPhone est joignable.
- **Synchro Mac ↔ iPhone** : préparée pour SwiftData + CloudKit (pas de contrainte `.unique`, valeurs par défaut partout) mais **inactive** tant que la capacité iCloud n'est pas ajoutée (nécessite l'Apple Developer Program payant). Sans elle, chaque appareil a ses propres données.

### 6.10 Synchronisation directe entre appareils (v7)

- **Transport** (`Orient/Services/SyncService.swift`) : MultipeerConnectivity (Bluetooth, Wi-Fi, Wi-Fi direct), service `orient-sync`, session chiffrée. Aucun serveur ni compte. Mac : entitlements `network.client/server` ; Info.plist complémentaire `Config/Orient-Info.plist` (réseau local, Bonjour, Bluetooth). iOS : actif seulement au premier plan.
- **Appairage** : un appareil affiche un code à 6 chiffres (`beginHostingPairing`), l'autre le saisit (`join`) ; l'hôte transmet alors la clé secrète du groupe (32 octets). Ensuite les appareils se reconnaissent par `pid` = SHA-256 de la clé (la clé ne circule plus) ; un seul des deux invite l'autre (jeton d'instance le plus petit).
- **Échanges** : à la connexion et après chaque modification locale (`AppModel.commit`, humeur, widget), chaque appareil envoie un `SyncSnapshot` complet ; le receveur fusionne (`SyncMerge`, symétrique et déterministe), applique (`SyncStore.apply`) et renvoie le résultat si l'autre n'avait pas tout.
- **Règles de fusion** (`Shared/SyncModel.swift`, testées) : réglages d'une habitude et dossiers → `updatedAt` le plus récent ; validations → **jour par jour**, `Habit.dayStamps[jour]` le plus récent (données antérieures : nombre maximal) ; humeurs → `updatedAt` par jour ; suppressions → `SyncTombstone` (l'élément reste supprimé sauf s'il a été modifié après).
- **Sauvegardes** : avant la première ouverture de la base par une nouvelle version (build différent), `SharedStore` copie `Habits.store*` dans `Backups/` de l'App Group (10 dernières). `install.sh` arrête aussi le widget pendant l'installation pour qu'une ancienne version n'ouvre jamais la base pendant sa migration.
- **Règle** : toute modification d'une habitude doit mettre à jour `updatedAt` (`habit.touch()`) ou `dayStamps` (`toggle`, `decrement`, `reset`, `setCount` le font) ; ne jamais modifier `completions` directement.

### 6.6 Distribution et mises à jour

- Dépôt : `git@github.com:Zolkn-Sama/Orient.git` (privé), branche `main`.
- `scripts/setup-auto-update.sh` installe un agent launchd (`com.zolkn-sama.orient.updater`) qui lance `scripts/auto-update.sh` toutes les 5 minutes. Le script fait un `git fetch` dans une copie dédiée (`~/Library/Application Support/OrientUpdater/Orient`) ; si `origin/main` a changé, il lance `scripts/install.sh` puis affiche une notification. Journal : `~/Library/Logs/OrientUpdater.log`.
- Numéro de build = nombre de commits (`CURRENT_PROJECT_VERSION`), affiché dans Réglages → Version.
- **Règle** : tout ce qui est poussé sur `main` doit compiler, car c'est installé automatiquement.
- **Releases** : désactivées (le projet est open source et les DMG signés en développement exposeraient l'identité du développeur et l'identifiant du Mac). `release.sh --dmg-only` reste disponible en local ; l'option `--publish-releases` de l'updater existe mais n'est pas activée.
- **iPhone sans licence** : `.github/workflows/ios.yml` (GitHub Actions, `macos-26`) compile l'app iOS sans signature à chaque push, la signe ad hoc avec les entitlements, publie `Orient.ipa` + `altstore-source.json` dans une Release (5 dernières gardées). SideStore / AltStore réinstallent l'app avec l'identifiant Apple gratuit de la personne et la renouvellent tous les 7 jours. Ils renomment l'App Group et l'indiquent dans `ALTAppGroups` : `SharedStore.appGroup` le lit (app, ou app parente pour le widget).
- **Widgets Mac** : chaque compilation enregistre son Orient.app dans LaunchServices ; plusieurs copies de versions différentes font échouer les widgets (« Bundle version did not match », `bundleStubNotSupported`). `scripts/clean-launchservices.sh` (appelé par `install.sh` et `release.sh`) ne garde que `/Applications/Orient.app` et relance `chronod`.
- **Confidentialité** : commits signés avec l'adresse noreply de GitHub ; aucun nom, email ou chemin personnel dans le dépôt.
- **Compte gratuit** : profils de 7 jours liés à chaque appareil. L'updater recompile l'app Mac quand son profil expire dans moins de 2 jours (en retirant le profil d'Orient du cache Xcode pour en obtenir un neuf) et réinstalle l'iPhone chaque semaine. Un autre Mac doit compiler lui-même (Xcode + même identifiant Apple) : voir README.
- **Max est public** : les poses et répliques générées dans `Orient/Max/` sont versionnées ; les sources `RelaxMax.png` et `RépliqueMax.txt` restent en local (ignorées).

## 7. Conventions de code

- SwiftUI moderne : `@Query`, `@Environment(\.modelContext)`, `@Observable` si besoin d'un modèle de vue
- Pas de force unwrap (`!`) hors `SharedStore` et calculs de dates `Calendar` triviaux
- Toute la logique de dates passe par `Calendar.current` (jamais de `86400` codé en dur)
- Textes de l'interface en **français**
- Petits fichiers, une responsabilité par fichier
- Commentaires uniquement là où la logique n'est pas évidente

## 8. Plan de développement

- [x] **Jalon 1 — Socle** : modèle `Habit` + `ReminderTime`, `SharedStore`, App Group, liste et création d'habitudes
- [x] **Jalon 2 — Widget** : widget small/medium/large, `ToggleHabitIntent`, rafraîchissement à minuit
- [x] **Jalon 3 — Séries & jours** : `weekdays`, `isScheduled`, calcul de `streak` respectant les jours non prévus
- [x] **Jalon 4 — Rappels** : `HabitEditorView` avec horaires multiples, `ReminderScheduler`, autorisation
- [x] **Jalon 5 — Actions de notification** : catégorie, `NotificationDelegate`, « Fait ✓ » et « Plus tard »
- [x] **Jalon 6 — Finitions** : widget historique, couleurs, icône d'app, état vide (« Ajoute ta première habitude »)
- [ ] **Plus tard** : sync iCloud (CloudKit), connexions externes (Rappels Apple / Calendrier via EventKit)

## 9. Critères d'acceptation

- Cocher dans le widget met à jour l'app, et inversement, en moins de quelques secondes.
- À minuit, toutes les habitudes repassent à « non faites » sans perdre l'historique.
- Une habitude avec rappels à 8h00 et 20h00, cochée à 9h, ne déclenche **pas** la notification de 20h00.
- L'action « Fait ✓ » d'une notification coche l'habitude sans ouvrir l'app et met à jour le widget.
- Une habitude prévue seulement le lundi ne sonne pas les autres jours, et sa série n'est pas cassée par les autres jours.
- Supprimer une habitude supprime toutes ses notifications en attente.

## 10. Tests

- Tests unitaires (XCTest ou Swift Testing) pour `streak`, `isScheduled`, `toggle` et la génération des créneaux du `ReminderScheduler` (injecter une date « maintenant » et un `Calendar` pour rendre les tests déterministes).
- Test manuel des notifications : programmer un rappel 1 minute plus tard.

## 11. Pièges connus

- Widget vide → App Group différent entre les cibles, ou fichier `Shared/` absent d'une cible.
- Widget qui ne se met pas à jour → oubli de `reloadAllTimelines()` après une sauvegarde dans l'app.
- Les widgets interactifs ne fonctionnent pas avant macOS 14.
- Widget qui plante ou reste « busy » → le profil de signature du widget n'a pas l'App Group : `REGISTER_APP_GROUPS = YES` doit être activé sur **les deux** cibles. Ne pas laisser un widget lancé depuis Xcode figé dans le débogueur.
- Widget absent de la galerie → l'app n'est pas dans `/Applications` : lancer `scripts/install.sh`, puis clic droit sur le bureau → « Modifier les widgets » → « Orient ».
