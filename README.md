# RightClickGuard

RightClickGuard est un petit utilitaire macOS de barre des menus. Il laisse passer
le premier clic droit, puis ignore les nouveaux clics droits pendant une seconde
afin de filtrer les faux contacts d'une souris défectueuse.

## Utilisation

1. Compiler l'application avec les instructions ci-dessous, puis ouvrir `dist/RightClickGuard.app`.
2. Choisir **Installer et ouvrir à la connexion**. L'application se copie une
   seule fois dans `~/Applications` et se relance depuis cet emplacement stable.
3. Autoriser RightClickGuard dans **Réglages Système > Confidentialité et
   sécurité > Accessibilité**.
4. L'icône de souris dans la barre des menus devient verte quand la protection
   est active.

L'application est signée localement (signature ad hoc), sans notarisation. Si macOS bloque son ouverture, consultez les réglages de confidentialité et de sécurité ; n'autorisez l'application qu'après avoir examiné les sources.

Le délai par défaut est de 1 seconde. Le menu permet de choisir 0,25, 0,5, 1,
1,5 ou 2 secondes, de suspendre la protection et de voir combien de clics ont
été filtrés. **Ouvrir à la connexion** utilise un agent local persistant et ne
nécessite ni certificat Apple ni réinstallation aux sessions suivantes.

## Confidentialité

Le filtre sélectionne uniquement les événements de clic droit. Le compteur est maintenu en mémoire et le délai choisi est enregistré dans les préférences locales. Aucune télémétrie, connexion réseau ni transmission des événements de souris. L'autorisation d'accessibilité est requise par macOS pour filtrer les clics.

## Désinstallation

Décochez **Ouvrir à la connexion**, quittez le programme, supprimez l'application et retirez son autorisation d'accessibilité.

## Compilation depuis les sources

macOS 13 ou plus récent et les outils de développement Apple sont nécessaires.

```sh
chmod +x build-app.sh
./build-app.sh
```
