# Réglages personnels Quickshell

Après avoir installé et lancé Quickshell une première fois, restaure le dossier
`~/Pictures/walls-random` depuis ta sauvegarde, puis exécute depuis le dépôt :

```sh
bash dots-extra/personal/restore-wallpaper-settings.sh
```

Le script utilise `jq` et `xdg-user-dir`. Il réactive le sélecteur intégré et
ajoute le lien **Wallpapers → walls-random** dans le dossier Images configuré
sur la machine. Tu peux le relancer sans écraser un dossier existant ni
remplacer tes autres réglages.

Les images et le script `~/.local/bin/apply-random-wallpaper.sh` utilisé par
**Ctrl + Alt + Espace** sont à restaurer séparément. Les modifications du clic
sur les notifications sont dans le code Quickshell du dépôt.
