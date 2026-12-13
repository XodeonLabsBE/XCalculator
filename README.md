# xCalculator

xCalculator est une calculatrice pour iPhone et iPad à partir d’iOS 17. Les calculs et l’historique restent sur l’appareil.

## Écran et clavier

Le résultat s’affiche sur une ligne de chiffres à sept segments. Les petits traits en haut séparent les milliers. Le point en bas marque les décimales. À gauche, `M` indique une valeur en mémoire, `−` un nombre négatif et `E` une erreur. La ligne sous l’écran affiche le calcul ou le message d’erreur. L’icône de copie place le résultat dans le presse-papiers.

- Utilise `⌫` pour retirer le dernier caractère, `C` pour effacer la dernière entrée et `AC` pour remettre le calcul à zéro.
- Utilise `M+` ou `M−` pour modifier la mémoire, `MR` pour la rappeler et `MC` pour la vider.
- Touche **Scientifique** pour afficher la trigonométrie, les logarithmes, les puissances, les constantes, les parenthèses et la factorielle. La touche **DEG/RAD** change l’unité des angles et actualise l’aperçu.
- Touche l’horloge pour retrouver les derniers calculs. Sélectionne une ligne pour reprendre le calcul.

Les touches utilisent Liquid Glass sur iOS 26 et un effet de relief sur les versions antérieures.

## Retours haptiques

Ouvre **Réglages → Retours haptiques** sur un appareil compatible. Choisis une intensité de frappe douce, normale ou forte. Les quatre boutons d’aperçu permettent de sentir les retours de saisie, d’opération, de résultat et d’erreur sans modifier le calcul.

Les touches de mémoire, l’effacement, les changements de mode, l’historique et la copie ont également un retour tactile. Le bouton **Activer les retours** permet de couper tous les retours émis par l’app.

## Générer l’IPA

Le workflow [Build unsigned iOS IPA](https://github.com/XodeonLabsBE/XCalculator/actions/workflows/ios-ipa.yml) compile l’app pour iOS quand le projet ou son code change sur `main`. Dans une exécution terminée, télécharge l’archive **XCalculator-unsigned-IPA** et extrais `XCalculator-unsigned.ipa`. Le fichier doit être signé pour l’installation, par exemple avec Sideloadly.

Pour générer le fichier sur un Mac avec Xcode 26, lance cette commande à la racine du dépôt.

```bash
bash build-unsigned-ipa.sh
```

Le fichier est créé dans `build/XCalculator-unsigned.ipa`.
