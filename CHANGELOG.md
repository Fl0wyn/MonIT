## Change Log

### [2.0.0] - 14/12/2026

Réécriture complète.

- [ **➕** ] Rapport HTML autonome (Vue 3 + TypeScript) : plus de serveur web, plus de `tiny.exe`
- [ **➕** ] Politique de sécurité du contenu (CSP) stricte par empreintes et Trusted Types
- [ **➕** ] Tableau de bord : stockage, matériel, sauvegardes et sécurité en un coup d'œil
- [ **➕** ] Section Sécurité : mises à jour Windows, redémarrage en attente, Defender, pare-feu, SMBv1, RDP/NLA, UAC
- [ **➕** ] Disques physiques (Storage), état des grappes RAID et du châssis OpenManage
- [ **➕** ] Historique de fiabilité : indice de stabilité et incidents des 30 derniers jours
- [ **➕** ] Mode sombre automatique, mise en page adaptée à l'impression
- [ **➕** ] Paramètres `-Pdf`, `-NoOpen`, `-OutputDirectory`, `-SpeedTest`, `-Update`, `-PassThru`
- [ **➕** ] Alerte si le dossier d'installation est modifiable par un compte non administrateur
- [ **🔧** ] Collecte parallèle : rapport environ 3 fois plus rapide
- [ **🔧** ] Installation dans `%ProgramFiles%\MonIT` (ACL restreintes) au lieu de `C:\Exploitation\MonIT`
- [ **🔧** ] Rapports conservés dans `%LOCALAPPDATA%\MonIT\Rapports` (30 derniers)
- [ **🔧** ] Mises à jour : notification uniquement, installation sur demande (`-Update`) depuis une release vérifiée par SHA-256 ; plus d'exécution de code depuis `master` à chaque lancement
- [ **🔧** ] Le test de débit devient optionnel (`-SpeedTest`) : il n'accepte plus la licence Ookla sans le dire
- [ **🔧** ] OpenManage interrogé en lecture seule (plus de modification du séparateur `omconfig`)
- [ **🔧** ] Données transmises en JSON échappé (plus de JSON construit par concaténation)
- [ **❌** ] Téléchargement automatique du PDF à l'ouverture (remplacé par le bouton « Imprimer / PDF » et `-Pdf`)
- [ **❌** ] Exécutables `MonIT.exe`, `tiny.exe` et `speedtest.exe` embarqués

---

### [1.8] - 08/07/2022

- [ **🔧** ] Remplacement de "Veeam" par "Veeam Agent"

---

### [1.7] - 13/05/2022

- [ **🔧** ] Alignement des icônes et augmentation de la barre des disques
- [ **🔧** ] Mise à jour des dépendances

### [1.6] - 08/04/2022

- [ **➕** ] Téléchargement automatique en PDF du résultat
- [ **🔧** ] Arrêt du serveur Web (tiny.exe) après 1 minutes

### [1.5] - 31/03/2022

- [ **❌** ] Suppression du footer

### [1.4] - 31/03/2022

- [ **➕** ] Ajout d'un export PDF
- [ **🔧** ] L'exécutable se lance à la fin d'une mise à jour

### [1.3] - 29/03/2022

- [ **🔧** ] Correction de l'affichage de la version
- [ **➕** ] Ajout d'une barre de défilement sur l'historique
- [ **🔧** ] Modification de Veeam en Veeam Agent

### [1.2] - 26/03/2022

- [ **➕** ] Ajout d'un titre au tableau de la santé du matériel
- [ **🔧** ] Correction de l'affichage en cas de carte RAID non trouvée dans l'OpenManage
- [ **🔧** ] Modification du système de mise à jour
- [ **❌** ] Suppression de la barre de navigation
- [ **❌** ] Suppression du fond bleu sur les listes

### [1.1] - 06/03/2022

- [ **🔧** ] N'affiche plus des disques de RAID si la valeur est vide
- [ **🔧** ] Correction 'NaN' de l'erreur dans le cas ou un serveur possède un seul disque

### [1.0] - 06/03/2022

- [ **➕** ] first commit
