# Créer un adaptateur

[English](../getting-started.md) · [中文](../zh-CN/getting-started.md) · [Français](../fr-FR/getting-started.md) · [Español](../es-ES/getting-started.md) · [Русский](../ru-RU/getting-started.md) · [العربية](../ar-SA/getting-started.md)

Un adaptateur connecte une source de stockage à MirrorPulse. Construisez et vérifiez d’abord le paquet d’exemple, puis remplacez le stockage en mémoire étape par étape. Chaque paquet déclare une racine et peut être déployé plusieurs fois.

## Prérequis

Installez PowerShell 7 et le SDK .NET choisi dans le fichier `global.json` du modèle. Utilisez Windows 11 x64 ou ARM64 pour exécuter le Worker correspondant. macOS et Linux peuvent produire les paquets Windows. Préparez un environnement MirrorPulse distinct et un stockage de test que vous contrôlez.

## Construire le paquet d’exemple

Créez un dépôt à partir du [modèle d’adaptateur](https://github.com/mirrorpulse/adapter-template) et clonez-le. Lancez `Build-Adapter.cmd` sous Windows ou `./build-adapter.sh` sous macOS ou Linux. Vous pouvez également exécuter la commande suivante à la racine du dépôt.

```powershell
pwsh ./Build-Adapter.ps1 -Version 1.0.0-preview.1
```

Le script place le paquet `.mpadapter` pour x64 et ARM64 dans `artifacts/release` et le signe avec une clé de développement jetable. Conservez le paquet et le fichier de signature ensemble. Utilisez un environnement de test qui fait confiance à cet éditeur de développement.

## Lire et écrire un fichier de test

Clonez dans un dossier vide au chemin court. En cas de MSB3030 sur runtimeconfig.json, réessayez dans ce dossier avec le SDK imposé. Installez PowerShell 7 et GitHub CLI sous Windows. Utilisez gh auth login pour télécharger le banc de test public. Après la première compilation, exécutez ce bloc à la racine du modèle avec un seul paquet.

```powershell
$packages = @(Get-ChildItem artifacts/release -Recurse -Filter '*.mpadapter')
if ($packages.Count -ne 1) { throw 'Use a clean checkout with one package' }
$package = $packages[0].FullName
$key = [Security.Cryptography.RSA]::Create()
try {
    $key.ImportFromPem([IO.File]::ReadAllText("$package.public.pem"))
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($key.ExportSubjectPublicKeyInfo()))
} finally { $key.Dispose() }
Get-FileHash -LiteralPath $package -Algorithm SHA256 | Select-Object -ExpandProperty Hash
pwsh ./eng/verify-template-worker.ps1 -PackagePath $package
```

Comparez la première empreinte avec celle de la clé DER SubjectPublicKeyInfo via un canal indépendant fiable. La seconde identifie le paquet entier. Arrêtez en cas d’écart. La clé temporaire change à chaque compilation. Le signataire attendu est MirrorPulse Dry Run. Testez les mêmes octets signés sur les deux architectures.

Ouvrez readme.txt dans un déploiement jetable. Lisez les six premiers octets (Memory), modifiez une copie, enregistrez, rouvrez et comparez les octets. Renommez puis supprimez la copie. Vérifiez l’isolation avec un second déploiement. L’exemple perd ses modifications à la fermeture. Gardez vos données ailleurs.

Suivez la requête de Program.cs à MemoryWorker.cs. Placez des points d’arrêt dans ListAsync et ReadAsync puis BeginUploadAsync et ReceiveChunkAsync. Limites de 2 MiB par fichier et 8 MiB par source. MutateAsync gère déplacements et suppressions. Testez une révision périmée et une annulation. Pour une source persistante, enregistrez ensemble modification, ID, empreinte de requête et révision finale. Relisez le reçu lors d’une reprise. Refusez une requête modifiée et signalez les résultats incertains.

[MemoryWorker.cs](https://github.com/mirrorpulse/adapter-sdk/blob/develop/samples/MirrorPulse.Adapter.SampleWorker/MemoryWorker.cs) · [Local](https://github.com/mirrorpulse/adapter-local) · [Worker v2](https://github.com/mirrorpulse/adapter-sdk/blob/develop/spec/worker-v2.md)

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

1. Dans Paramètres → Installer un Adapter, choisissez le paquet et son fichier .public.pem. Vérifiez identifiant, éditeur, signataire, usage et empreinte avant d’accorder votre confiance. Confirmez ensuite l’installation séparément. Refusez les paquets non signés. Réservez la commande suivante aux signataires déjà approuvés.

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

Utilisez une identité stable et gardez les paramètres PFX dans la CI protégée. Publiez paquet, signature, clé publique et somme de contrôle. Annoncez séparément l’empreinte. Installez une version supérieure en parallèle, basculez un déploiement et vérifiez les lectures et écritures avant de migrer les autres. En cas d’échec suspendez-le et revenez à la dernière version compatible approuvée. Ne remplacez jamais les octets publiés.

`MIRRORPULSE_ADAPTER_SIGNING_PFX_BASE64` · `MIRRORPULSE_ADAPTER_SIGNING_PFX_PASSWORD` · `pwsh ./Build-Adapter.ps1 -Version 1.0.0 -ReleaseSignature`

## SDK · Windows

```powershell
git clone -b develop https://github.com/mirrorpulse/adapter-sdk.git C:\SDK
Set-Location C:\SDK
dotnet restore MirrorPulse.Adapter.sln --locked-mode
dotnet build MirrorPulse.Adapter.sln -c Release --no-restore
dotnet run --project tests/MirrorPulse.Adapter.ContractTests -c Release --no-build
```

`Actual memory Worker process conformance passed.`
