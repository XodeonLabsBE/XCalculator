# xCalculator

Une calculatrice iPhone et iPad native, en français, avec fonctions scientifiques, historique local et touches Liquid Glass discrètes pour les commandes principales.

## Fonctions

- Calculs enchaînés avec parenthèses, priorités opératoires, pourcentages, puissances, racines et factorielle.
- Trigonométrie directe et inverse avec choix degrés/radians, logarithmes, `π`, `e` et valeur absolue.
- Mémoire M+, M−, MR et MC, presse-papiers, vibrations légères réglables et historique local effaçable.
- Thème système, clair ou sombre ; mise en page adaptée à l’iPhone et à l’iPad.
- Les contrôles de navigation utilisent Liquid Glass sur iOS 26 et un matériau système adapté sur iOS 17 à 25. Le clavier reste opaque pour garder les chiffres lisibles, conformément aux conseils d’Apple sur la hiérarchie des matériaux.
- Aucun compte, publicité, suivi, réseau ou service externe.

## Générer l’IPA

Ce dossier contient le projet Xcode et le workflow GitHub Actions. Un push sur `main` compile une IPA non signée sur un runner macOS 26, vérifie l’exécutable de l’app et publie le fichier comme artefact Actions (conservé 30 jours). Le script `build-unsigned-ipa.sh` permet aussi de produire la même IPA directement sur un Mac avec Xcode 26 ou plus récent.

Sur un Mac avec Xcode installé :

```bash
cd XCalculator
chmod +x build-unsigned-ipa.sh
./build-unsigned-ipa.sh
```

L’IPA non signé peut ensuite être signé et installé avec Sideloadly et un compte Apple gratuit. Une signature gratuite doit être renouvelée périodiquement. Aucun compte Apple Developer payant n’est requis pour cette installation personnelle.

Pour une IPA réellement compilée, reconnecte le constructeur d’applications mobile Manus afin qu’il puisse lancer une compilation macOS à distance. Le dépôt XOS existant avait été compilé par GitHub Actions sur un runner macOS ; cette méthode enverrait le nouveau code sur GitHub, ce que tu as demandé d’éviter.
