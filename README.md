<div align="center">
	<img src=".github/MonIT.svg" width="96"/>
	<h1>MonIT</h1>
	<img src="https://img.shields.io/badge/version-2.0.0-informational.svg?style=for-the-badge" />
	<img src="https://img.shields.io/badge/statut-stable-success.svg?style=for-the-badge" />
	<br/><br/>
</div>

Rapport d'état d'un serveur Windows, en une page HTML autonome : système, volumes, disques
physiques, santé matériel Dell OpenManage, sauvegardes (Windows Server Backup, Veeam Agent),
points de sécurité, réseau et historique de fiabilité.

## Prérequis

- Windows Server 2016 ou supérieur (ou Windows 10/11), Windows PowerShell 5.1 ou PowerShell 7
- Un navigateur récent (Edge, Chrome, Firefox) pour lire le rapport
- Droits administrateur pour l'installation, et recommandés pour l'exécution
  (Windows Server Backup, OpenManage et SMB nécessitent l'élévation)

## Installation

Dans une console PowerShell **administrateur** :

```powershell
$v = '2.0.0'
$installer = Join-Path $env:TEMP 'MonIT-install.ps1'
Invoke-WebRequest -UseBasicParsing "https://github.com/Fl0wyn/MonIT/releases/download/v$v/install.ps1" -OutFile $installer
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $installer -Version $v
```

L'installateur :

1. télécharge `MonIT.zip` depuis la release demandée et **vérifie son empreinte SHA-256**
   (empreinte calculée par GitHub et fichier `MonIT.zip.sha256` de la release) ; sans empreinte,
   l'installation est refusée ;
2. si les scripts sont signés (Authenticode), exige que toutes les signatures soient valides ;
3. installe dans `%ProgramFiles%\MonIT`, dossier modifiable uniquement par les Administrateurs et SYSTEM ;
4. crée le raccourci **MonIT** sur le Bureau public (lancé avec élévation UAC) ;
5. supprime la version 1.x (`C:\Exploitation\MonIT`, `MonIT.exe`, serveur web `tiny.exe`).

Les serveurs en version 1.x migrent automatiquement à leur prochain lancement de `MonIT.exe`.

### Serveur sans accès Internet

Copier `MonIT.zip` et `install.ps1` de la release, puis, avec l'empreinte indiquée dans `MonIT.zip.sha256` :

```powershell
.\install.ps1 -PackagePath D:\MonIT.zip -Sha256 <empreinte>
```

## Utilisation

Double-cliquer sur **MonIT** sur le Bureau. Le rapport s'ouvre dans le navigateur ; le bouton
**Imprimer / PDF** permet de l'enregistrer en PDF.

En ligne de commande :

```powershell
& "$env:ProgramFiles\MonIT\MonIT.ps1"                    # rapport ouvert dans le navigateur
& "$env:ProgramFiles\MonIT\MonIT.ps1" -Pdf -NoOpen       # HTML + PDF, sans ouverture (tâche planifiée)
& "$env:ProgramFiles\MonIT\MonIT.ps1" -SpeedTest         # ajoute un test de débit Ookla
& "$env:ProgramFiles\MonIT\MonIT.ps1" -Update            # installe la dernière version vérifiée
```

| Paramètre          | Effet                                                                                   |
| ------------------ | --------------------------------------------------------------------------------------- |
| `-OutputDirectory` | Dossier des rapports (par défaut `%LOCALAPPDATA%\MonIT\Rapports`, privé à l'utilisateur) |
| `-Pdf`             | Produit aussi un PDF (Edge ou Chrome en mode headless)                                  |
| `-NoOpen`          | N'ouvre pas le rapport à la fin                                                         |
| `-SpeedTest`       | Test de débit avec [Speedtest CLI](https://www.speedtest.net/fr/apps/cli) (à installer, service tiers) |
| `-NoUpdateCheck`   | Ne contacte pas GitHub pour signaler une nouvelle version                                |
| `-Update`          | Télécharge, vérifie et installe la dernière version (élévation UAC)                     |
| `-KeepReports`     | Nombre de rapports conservés (30 par défaut)                                            |
| `-PassThru`        | Renvoie l'objet du rapport                                                               |

## Sécurité

- **Aucun serveur web** : le rapport est un fichier HTML autonome, avec une politique CSP stricte
  (aucune ressource externe, aucun script autre que celui du rapport, Trusted Types).
- **Aucune donnée ne quitte le serveur**, sauf la vérification de version (API GitHub,
  désactivable avec `-NoUpdateCheck`) et le test de débit explicitement demandé avec `-SpeedTest`.
- **Pas de mise à jour automatique** : MonIT signale une nouvelle version ; `-Update` l'installe
  après vérification SHA-256. Aucun code n'est exécuté directement depuis la branche `master`.
- **Installation protégée** : MonIT signale dans le rapport tout fichier de son dossier
  modifiable par un compte non administrateur (risque d'élévation de privilèges).
- **Lecture seule** : MonIT ne modifie pas la configuration du serveur (OpenManage interrogé
  avec `omreport` uniquement).
- L'empreinte SHA-256 garantit l'intégrité du paquet publié dans la release. Pour garantir aussi
  son origine, signer les scripts (`build.ps1 -CertificateThumbprint ...`).

## Désinstallation

```powershell
& "$env:ProgramFiles\MonIT\install.ps1" -Uninstall
```

Les rapports déjà générés (`%LOCALAPPDATA%\MonIT\Rapports`) sont conservés.

## Développement

Prérequis : Node.js 20+.

```powershell
npm ci
npm run dev        # interface avec les données d'exemple (sample/data.json)
.\build.ps1        # rapport autonome + paquet dist\MonIT.zip et son empreinte
.\publish.ps1      # release GitHub (demande confirmation)
```

Structure :

- `powershell/` : script principal et collecteurs (Windows PowerShell 5.1 et PowerShell 7) ;
- `src/` : interface Vue 3 + TypeScript, compilée en un seul fichier HTML (Vite) ;
- `tools/inline-csp.mjs` : calcule les empreintes CSP du script et du style intégrés ;
- `scripts/install.ps1` : installateur (en ASCII : exécuté par les versions 1.x pour migrer).

Pour publier une version : mettre à jour `VERSION`, `package.json` et `CHANGELOG.md`, lancer
`build.ps1` puis `publish.ps1`, **puis** fusionner dans `master` (les versions 1.x suivent `master`
et téléchargent l'installateur de la release).

## Ressources

- [Vue.js](https://vuejs.org/) et [Vite](https://vite.dev/)
- [Speedtest CLI](https://www.speedtest.net/fr/apps/cli)
