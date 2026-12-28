# RightClickGuard — guide rapide

## Installation

1. Quittez toute ancienne version de RightClickGuard.
2. Compilez depuis les sources (voir README), puis ouvrez `dist/RightClickGuard.app`.
3. Choisissez **Installer et ouvrir à la connexion**. RightClickGuard se copie
   une seule fois dans votre dossier `~/Applications`, puis se relance depuis
   cet emplacement permanent.
4. Dans **Réglages Système > Confidentialité et sécurité > Accessibilité**,
   autorisez **RightClickGuard**. L'icône devient verte dès que la protection
   fonctionne.

L'application est signée localement, sans notarisation. Consultez les réglages de confidentialité et de sécurité si macOS la bloque.

## Fonctionnement

- Le premier clic droit est transmis normalement.
- Tout nouveau clic droit produit dans la seconde qui suit est bloqué.
- Le clic gauche, la molette et les mouvements de souris ne sont pas modifiés.
- Le menu permet de choisir un délai entre 0,25 et 2 secondes, de suspendre la
  protection et de voir le nombre de clics parasites bloqués.
- **Ouvrir à la connexion** reste activé entre les sessions. L'installation
  n'est faite qu'une fois ; il n'est plus nécessaire de conserver ou de rouvrir
  l'archive téléchargée.

Un délai d'une seconde empêche aussi volontairement un double-clic droit rapide.
Si cela gêne votre usage, essayez 0,5 seconde depuis le menu.

## Désinstallation

Décochez **Ouvrir à la connexion**, quittez RightClickGuard depuis son menu, puis placez l'application dans la
Corbeille. Vous pouvez ensuite retirer son autorisation dans les réglages
d'accessibilité.

RightClickGuard fonctionne entièrement en local, sans connexion Internet ni
collecte de données.
