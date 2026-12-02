# RetroEQ

Visualiseur audio d'inspiration rétro pour Apple TV, écrit en SwiftUI.

## Styles

Quatre styles d'affichage, au choix :

- **Bâtons** : barres de fréquences
- **Ondes** : ondes néon
- **VU-mètre**
- **Circulaire** : spectre en cercle

Des thèmes de couleurs et des réglages (`EQSettings`) permettent de personnaliser le rendu.

## Fonctionnement

tvOS ne donne pas accès au flux audio des autres apps. RetroEQ génère donc l'animation à partir d'oscillateurs (sommes de sinusoïdes) et lit `MPNowPlayingInfoCenter` pour savoir si un média est en cours : l'animation s'intensifie pendant la lecture, et le titre et l'artiste s'affichent.

## Structure

```
RetroEQ/
  AudioAnalyzer.swift          Génération des niveaux et suivi du média en cours
  FrequencyBarsView.swift      Style « Bâtons »
  NeonWaveView.swift           Style « Ondes »
  VUMeterView.swift            Style « VU-mètre »
  CircularSpectrumView.swift   Style « Circulaire »
  EQColorScheme.swift          Thèmes de couleurs
  EQSettings.swift             Réglages
  ScreenSaverView.swift        Vue plein écran
RetroEQScreenSaver/
  ScreenSaverViewController.swift   Économiseur d'écran (expérimental)
```

L'économiseur d'écran n'est pas encore une cible du projet Xcode : la marche à suivre pour l'ajouter est décrite en tête de `ScreenSaverViewController.swift`.

## Compiler

Ouvrez `RetroEQ.xcodeproj` dans Xcode, choisissez votre équipe dans *Signing & Capabilities*, puis lancez l'app sur une Apple TV ou dans le simulateur tvOS (tvOS 26.5 minimum).
