# Créer un adaptateur

Un adaptateur connecte une source de stockage à MirrorPulse. Construisez et vérifiez d’abord le paquet d’exemple, puis remplacez le stockage en mémoire étape par étape. Chaque paquet déclare une racine et peut être déployé plusieurs fois.

## Prérequis

Installez PowerShell 7 et le SDK .NET choisi dans le fichier `global.json` du modèle. Utilisez Windows 11 x64 ou ARM64 pour exécuter le Worker correspondant. macOS et Linux peuvent produire les paquets Windows. Préparez un environnement MirrorPulse distinct et un stockage de test que vous contrôlez.

## Construire le paquet d’exemple

Créez un dépôt à partir du [modèle d’adaptateur](https://github.com/mirrorpulse/adapter-template) et clonez-le. Lancez `Build-Adapter.cmd` sous Windows ou `./build-adapter.sh` sous macOS ou Linux. Vous pouvez également exécuter la commande suivante à la racine du dépôt.

```powershell
pwsh ./Build-Adapter.ps1 -Version 1.0.0-preview.1
```

Le script place le paquet `.mpadapter` pour x64 et ARM64 dans `artifacts/release` et le signe avec une clé de développement jetable. Conservez le paquet et le fichier de signature ensemble. Utilisez un environnement de test qui fait confiance à cet éditeur de développement.

## Définir l’identité du paquet et les champs de connexion

- `eng/release-manifest.json`. Définissez un identifiant unique, l’éditeur, la clé de la racine et la plage de protocole. Après publication, conservez l’identifiant et la clé.
- `template/package/forms/config.xml`. Déclarez les champs de connexion de chaque déploiement et indiquez lesquels sont obligatoires.
- `template/package/locales/`. Traduisez le titre, la description, les libellés des champs et des options et le texte alternatif des images. Conservez les mêmes clés dans toutes les langues.
- `template/package/assets/logo.png`. Fournissez une image locale et actualisez son chemin dans le manifeste si elle change.
- `samples/MirrorPulse.Adapter.SampleWorker/`. Remplacez le stockage en mémoire en conservant la gestion des processus et des messages fournie par le SDK.

Consultez [Configuration du paquet](../package-configuration.md) pour les exemples de formulaires, de langues et d’autorisation. L’hôte MirrorPulse affiche le formulaire et conserve les résultats d’autorisation. Le Worker reçoit les paramètres nécessaires et des références d’identifiants opaques.

## Vérifier la lecture, l’écriture et la reprise

Implémentez d’abord le parcours des répertoires, la lecture des métadonnées et la lecture d’une plage bornée. Respectez la clé de racine de la requête et limitez chaque curseur à son répertoire. Signalez un conflit si la version ne satisfait pas la condition d’écriture. Si les écritures sont prises en charge, testez une nouvelle tentative et un redémarrage du Worker avec le même identifiant d’opération. Consultez [Implémenter un Worker](../implementing-a-worker.md).

## Installer et exécuter un déploiement

1. Reconstruisez le paquet et installez-le dans la gestion des adaptateurs de MirrorPulse. Avec une édition standard qui fait confiance à l’éditeur de test, vous pouvez aussi utiliser la commande suivante.

   ```powershell
   mp adapter install --package 'C:\path\to\your-adapter.mpadapter'
   ```

2. Créez un déploiement pour la version installée. Renseignez les champs obligatoires, enregistrez-les et activez le déploiement si nécessaire.
3. Vérifiez que le Worker est connecté et que le dossier affiche uniquement la source configurée. Ouvrez un petit fichier et comparez les octets.
4. Si les écritures sont prises en charge, modifiez un fichier de test et vérifiez la modification à la source. Arrêtez puis relancez l’hôte et vérifiez les paramètres ainsi que le périmètre de la racine.

Suivez [Tester et publier un adaptateur](../test-and-publish.md) pour vérifier le véritable paquet signé sur les deux architectures Windows avant publication. Les noms de l’API et les champs machine restent en anglais.

## Vérifier la session du Worker

Au démarrage, lisez les arguments avec `AdapterWorkerProcessArguments` puis ouvrez la connexion avec `AdapterNamedPipeClient`. Limitez `AdapterControlChannel` à l’instance et à la session. Envoyez Hello et conservez l’identifiant de requête. Après réception du Ready correspondant, appelez `AdapterHandshake.ValidateReady` avant de sélectionner le protocole. Utilisez les seules capacités négociées. Lisez les paramètres et la racine autorisée, puis envoyez Connected après connexion. Une racine désactivée reste déconnectée du stockage.

Utilisez un seul lecteur de trames et sérialisez les écritures complètes. Acceptez la demande d’annulation correspondante pendant un téléversement. Fermez les flux et libérez les ressources de transfert temporaires à l’arrêt. Écartez les identifiants et les erreurs brutes du serveur des réponses et des journaux ordinaires.

## Tester et publier

Exécutez la vérification ci-dessous à la racine du dépôt créé depuis le modèle. Créez deux déploiements avec une source temporaire et confirmez l’isolation de leur configuration et de leur état. Testez la pagination et les plages d’octets. Une révision périmée, une mauvaise racine ou un curseur invalide doivent être refusés. Si la source accepte les écritures, testez un téléversement interrompu et une réponse perdue. Vérifiez l’identifiant d’opération et le nettoyage après annulation. Si le résultat reste impossible à établir, signalez-le explicitement.

```powershell
pwsh ./eng/verify.ps1
```

Le paquet contient une seule racine, les Workers `win-x64` et `win-arm64`, les ressources locales et les mentions requises. Qualifiez les mêmes octets signés sur les deux architectures avec le signataire et la politique de confiance prévus. Relevez le commit, le SHA-256 du paquet et les observations. Gardez stables la clé de racine et les identifiants de champs et d’options publiés. Des octets différents exigent une nouvelle version.
