# RetroEQ

Visualiseur audio d'inspiration rétro pour Apple TV, écrit en SwiftUI.

## Styles

Huit styles d'affichage, au choix :

- **Bâtons** : barres de fréquences
- **Ondes** : ondes néon
- **VU-mètre**
- **Circulaire** : spectre en cercle
- **Oscilloscope** : forme d'onde
- **Cascade**
- **Crêtes**
- **Pulsations**

Des thèmes de couleurs et des réglages (`EQSettings`) permettent de personnaliser le rendu.

## Fonctionnement

tvOS ne donne à aucune app accès au flux audio du système. RetroEQ contourne la limite en confiant l'écoute à un autre appareil du réseau local, qui envoie seulement les niveaux de fréquences à l'Apple TV :

```
 Mac (RetroEQ Mac)        ─┐
   son système, Core Audio │   UDP, ~90 paquets/s       Apple TV (RetroEQ)
                           ├─ 32 bandes + forme d'onde ─▶ découverte Bonjour
 iPhone (RetroEQ Ear)     ─┘   + titre (ShazamKit)        _retroeq._udp
   micro de la pièce
```

- **RetroEQ Mac** (barre de menus, macOS 14.4+) capte tout le son joué par le Mac (Spotify, Musique, navigateur…) avec un *process tap* Core Audio. Il suffit de l'autorisation « Enregistrement audio du système uniquement » (Réglages Système › Confidentialité et sécurité › Enregistrement de l'écran et de l'audio système), sans enregistrement de l'écran ni accès au micro. Le son n'est ni enregistré ni transmis.
- **RetroEQ Ear** (iPhone) écoute la pièce avec le micro, pour une platine, une chaîne hi-fi ou une enceinte.
- Les deux calculent une FFT (Accelerate), la regroupent en 32 bandes logarithmiques avec un gain automatique, et reconnaissent le morceau avec ShazamKit.
- **RetroEQ** (Apple TV) annonce le service en Bonjour et affiche les vrais niveaux dès qu'un paquet arrive. Sans émetteur, il revient à l'animation simulée et lit `MPNowPlayingInfoCenter` pour savoir si un média est en cours.

## Structure

```
RetroEQ/                       App Apple TV
  AudioAnalyzer.swift          Niveaux réels (émetteur) ou simulés, média en cours
  LiveLevelsReceiver.swift     Réception UDP + annonce Bonjour
  FrequencyBarsView.swift      Style « Bâtons »
  NeonWaveView.swift           Style « Ondes »
  VUMeterView.swift            Style « VU-mètre »
  CircularSpectrumView.swift   Style « Circulaire »
  EQColorScheme.swift, EQSettings.swift, ScreenSaverView.swift
RetroEQMac/                    Émetteur Mac (barre de menus)
  SystemAudioTap.swift         Capture du son système (process tap Core Audio)
  TrackListener.swift          Reconnaissance du morceau (ShazamKit)
  MacEarModel.swift, RetroEQMacApp.swift
RetroEQEar/                    Émetteur iPhone (micro)
Shared/                        Partagé par les trois cibles
  LevelsPacket.swift, TrackPacket.swift   Format des paquets UDP
  SpectrumProcessor.swift      FFT → 32 bandes
  LevelSender.swift            Recherche Bonjour de l'Apple TV + envoi UDP
RetroEQScreenSaver/            Économiseur d'écran (expérimental, hors projet)
```

L'économiseur d'écran n'est pas encore une cible du projet Xcode : la marche à suivre pour l'ajouter est décrite en tête de `ScreenSaverViewController.swift`.

## Compiler

Ouvrez `RetroEQ.xcodeproj` dans Xcode, choisissez votre équipe dans *Signing & Capabilities*, puis lancez :

- **RetroEQ** sur l'Apple TV (tvOS 26.5 minimum) ;
- **RetroEQ Mac** sur le Mac (macOS 14.4 minimum), sur le même réseau. Au premier lancement, macOS demande l'accès au réseau local et à l'enregistrement de l'audio système ;
- ou **RetroEQ Ear** sur l'iPhone.

Pour la reconnaissance des morceaux, activez le service *ShazamKit* sur l'identifiant de chaque émetteur (`com.xaviervitali.RetroEQ.mac`, `com.xaviervitali.RetroEQ.ear`) dans le portail développeur Apple.
