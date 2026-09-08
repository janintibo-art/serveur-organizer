# Serveur Organizer

Accès distant aux films, séries et musique d'un PC, depuis le téléphone.

Les trois autres applications — Anime Organizer, Media Organizer, Music
Organizer — lisent ce qui est **sur le téléphone**. Celle-ci lit ce qui est
**sur le PC**. Une seule adresse à saisir, un seul jeton, un seul bouton de
réveil, quel que soit le type de fichier.

## Le serveur

Le PC fait tourner le script Python fourni à part, qui publie des dossiers
sur le réseau local. Il annonce la nature de chaque fichier — vidéo, audio,
sous-titre — pour que l'application choisisse le bon lecteur.

Point technique qui compte à l'usage : le serveur répond aux requêtes
partielles. Avancer dans un film ne retélécharge donc pas le fichier depuis
le début.

## Réveil du PC

Chaque serveur porte une **adresse HTTP libre** appelée pour l'allumer.
Volontairement libre : Tasmota, ESPHome ou un montage Arduino n'exposent pas
la même adresse, et coder en dur le format d'un appareil précis aurait
limité le choix du matériel.

Exemple pour un module Tasmota :

```
http://192.168.1.50/cm?cmnd=Power%20on
```

Quand le serveur ne répond pas, l'adresse est appelée puis l'application
interroge le serveur toutes les cinq secondes jusqu'au délai fixé. Un PC met
souvent plus d'une minute à démarrer et ouvrir sa session.

## Reprise de lecture

La position est enregistrée toutes les vingt secondes, pour la vidéo comme
pour l'audio. L'onglet **Reprendre** rassemble ce qui a été commencé et pas
terminé, tous serveurs confondus. Au-delà du seuil réglable, un fichier
disparaît de la liste.

## Limites

Réseau local uniquement. Le serveur n'a ni chiffrement ni protection contre
les tentatives répétées : pour un accès depuis l'extérieur, il faut un VPN.

## Confidentialité

Aucun fichier n'est copié sur le téléphone. Seules les positions de lecture
et les réglages sont enregistrés localement.
