-- AGRIFARM - Schema MySQL complet - 17 novembre 2026
-- Cible : MySQL 8.0.16+ ou MySQL 8.4, moteur InnoDB, encodage utf8mb4.
-- 93 tables ; elevage optionnel ; pas de donnees personnelles ni comptes par defaut.
-- Installation initiale dans une base VIDE : pas un script de migration.
-- Aucun DROP ni desactivation des cles etrangeres. En cas de reexecution,
-- CREATE TABLE echoue pour les tables existantes : ne pas utiliser --force.
-- Les DDL MySQL font des commits implicites : corriger un import interrompu avant reprise.
--
-- CONVENTIONS
-- Identifiants BIGINT UNSIGNED AUTO_INCREMENT ; codes metier separes.
-- Pour un client JS, transmettre les BIGINT en chaines si necessaire.
-- DECIMAL pour quantites/montants ; aucun FLOAT pour les montants.
-- Toutes les dates-heures sont stockees en UTC, conversion dans l'interface.
-- Les quantites *_base sont exprimees dans article.unite_base_id.
-- Les receptions/livraisons utilisent l'unite de la ligne de commande.
-- Les factures/commandes utilisent des prix unitaires hors taxe et remises en %.
-- Les montants des avoirs sont positifs ; leur type determine leur signe comptable.
-- Pas de taux fiscal par defaut : renseigner les taux applicables au dossier.
-- Les tarifs de main-d'oeuvre sont exprimes dans leur devise explicite.
-- Donnees de reference communes : unite, especes, varietes, races, type_sol, roles.
-- Les autres donnees sont rattachees directement ou indirectement a une exploitation.
--
-- REGLES A IMPLEMENTER DANS LE SERVICE METIER (non garanties par les seules FK)
-- 1. Verifier l'appartenance a la meme exploitation pour chaque relation, y compris
--    articles, parcelles, campagnes, employes, tiers, entrepots, paiements et documents.
--    Les FK simples de ce script ne constituent PAS une isolation multi-tenant.
-- 2. Verifier les permissions ; stocker uniquement un hash du mot de passe.
-- 3. Verifier les dimensions d'unites et la concordance article/lot/mouvement.
--    Les conversions sac->kg sont propres au conditionnement et ne vont pas dans
--    conversion_unite ; saisir en kg ou ajouter un modele de conditionnement.
-- 4. Verifier les dates reelles <= aujourd'hui et >= debut du cycle.
--    Verifier surfaces de cycles et recoltes <= surface disponible de la parcelle.
--    Controler les chevauchements de cultures selon le mode de culture retenu.
-- 5. Valider reception/recolte/livraison/consommation et creer les mouvements
--    dans UNE transaction. cle_idempotence est stable par ligne/opération.
--    Un mouvement est immediatement effectif, jamais un brouillon.
--    Les mouvements valides sont immuables ; une correction ajoute un inverse,
--    lie par annulation_de_id. Ne pas effacer un mouvement historique.
-- 6. Verrouiller une ressource stable (article ou lot) avant de lire puis sortir
--    du stock, pour empecher les stocks negatifs lors d'ecritures concurrentes.
--    Un article suivi_lot exige un lot ; un article suivi_stock exige un mouvement.
-- 7. Somme des lots de recolte = quantite recoltee convertie dans l'unite de base.
--    Chaque lot_recolte utilise un lot_stock distinct ; lot_recolte est sa provenance.
--    ENTREE_PROCESSUS = sortie de stock ; SORTIE_PROCESSUS = entree de stock.
--    Les rejets/pertes de transformation doivent etre explicitement documentes.
-- 8. Verifier que les lignes de reception/livraison appartiennent a la commande
--    indiquee et limiter les cumuls aux quantites commandees. Verifier les retours.
--    Une remise en stock apres retour exige un mouvement ; une perte non remise
--    en stock ne doit pas produire une seconde sortie d'un produit deja livre.
-- 9. Somme affectations <= montant du paiement ; meme devise, tiers et sens
--    coherent avec la facture. Verifier le solde du et les avoirs.
--    Aucun calcul de change n'est fourni ; devises differentes non affectables.
-- 10. depense = registre des charges ; facture = piece commerciale ; paiement =
--     tresorerie. Ne pas additionner ces trois sources comme des charges distinctes.
--     Une depense liee a ligne_facture est reglee via affectation_paiement.
--     reglement_depense est reserve aux depenses SANS ligne_facture.
--     Controler les sommes de ventilation des lignes de facture et des depenses.
--     Les temps de travail ne doivent pas etre recomptes si deja imputes en depenses.
-- 11. Quantites d'inventaire dans l'unite de base ; une seule ligne par
--     (inventaire, article, lot ou absence de lot, emplacement), a imposer en service.
--     Figer les mouvements ou definir un instant de coupure pendant l'inventaire.
-- 12. Elevage : race/espece coherentes, parents distincts de l'animal et sexes
--     coherents, pas de genealogie cyclique, dates coherentes ; une appartenance
--     active maximum par animal. Pas de double comptage individuel/collectif.
--     Un transfert collectif cree une sortie et une entree sous la meme reference.
-- 13. Toute FK est restrictive par defaut. Desactiver les referentiels utilises.
--     journal_audit est append-only via les droits applicatifs.
-- 14. Ce schema n'est pas une comptabilite generale, une paie, ni une gestion
--     fonciere juridique. Ces modules necessitent leurs propres extensions.
--
CREATE DATABASE IF NOT EXISTS agrifarm
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE agrifarm;
SET NAMES utf8mb4;
SET time_zone = '+00:00';


-- ===== ACCES =====

CREATE TABLE utilisateur (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  nom VARCHAR(150) NOT NULL,
  email VARCHAR(190) NOT NULL,
  telephone VARCHAR(30) NULL,
  mot_de_passe_hash VARCHAR(255) NOT NULL,
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE (email)
) ENGINE=InnoDB;

CREATE TABLE role (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  code VARCHAR(40) NOT NULL,
  nom VARCHAR(100) NOT NULL,
  description TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (code)
) ENGINE=InnoDB;

CREATE TABLE permission (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  code VARCHAR(100) NOT NULL,
  description TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (code)
) ENGINE=InnoDB;

CREATE TABLE role_permission (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  role_id BIGINT UNSIGNED NOT NULL,
  permission_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (role_id, permission_id),
  FOREIGN KEY (role_id) REFERENCES role (id),
  FOREIGN KEY (permission_id) REFERENCES permission (id)
) ENGINE=InnoDB;

-- ===== TERRAINS =====

CREATE TABLE exploitation (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  code VARCHAR(30) NOT NULL,
  nom VARCHAR(150) NOT NULL,
  adresse TEXT NULL,
  telephone VARCHAR(30) NULL,
  devise CHAR(3) NOT NULL DEFAULT 'MGA',
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE (code)
) ENGINE=InnoDB;

-- ===== ACCES =====

CREATE TABLE membre_exploitation (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  utilisateur_id BIGINT UNSIGNED NOT NULL,
  exploitation_id BIGINT UNSIGNED NOT NULL,
  role_id BIGINT UNSIGNED NOT NULL,
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE (utilisateur_id, exploitation_id),
  FOREIGN KEY (utilisateur_id) REFERENCES utilisateur (id),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (role_id) REFERENCES role (id)
) ENGINE=InnoDB;

-- ===== REFERENTIELS =====

CREATE TABLE unite (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  code VARCHAR(20) NOT NULL,
  nom VARCHAR(80) NOT NULL,
  dimension ENUM('MASSE','VOLUME','SURFACE','NOMBRE','TEMPS') NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (code)
) ENGINE=InnoDB;

CREATE TABLE conversion_unite (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  unite_source_id BIGINT UNSIGNED NOT NULL,
  unite_cible_id BIGINT UNSIGNED NOT NULL,
  facteur DECIMAL(20,10) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (unite_source_id, unite_cible_id),
  CHECK (facteur > 0),
  CHECK (unite_source_id <> unite_cible_id),
  FOREIGN KEY (unite_source_id) REFERENCES unite (id),
  FOREIGN KEY (unite_cible_id) REFERENCES unite (id)
) ENGINE=InnoDB;

CREATE TABLE categorie_article (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  categorie_parent_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, nom),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (categorie_parent_id) REFERENCES categorie_article (id)
) ENGINE=InnoDB;

CREATE TABLE article (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(40) NOT NULL,
  nom VARCHAR(150) NOT NULL,
  categorie_id BIGINT UNSIGNED NULL,
  unite_base_id BIGINT UNSIGNED NOT NULL,
  suivi_stock BOOLEAN NOT NULL DEFAULT TRUE,
  suivi_lot BOOLEAN NOT NULL DEFAULT TRUE,
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, code),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (categorie_id) REFERENCES categorie_article (id),
  FOREIGN KEY (unite_base_id) REFERENCES unite (id)
) ENGINE=InnoDB;

CREATE TABLE espece_vegetale (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  nom_commun VARCHAR(100) NOT NULL,
  nom_scientifique VARCHAR(150) NULL,
  PRIMARY KEY (id),
  UNIQUE (nom_commun)
) ENGINE=InnoDB;

CREATE TABLE variete_vegetale (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  espece_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  description TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (espece_id, nom),
  FOREIGN KEY (espece_id) REFERENCES espece_vegetale (id)
) ENGINE=InnoDB;

CREATE TABLE intrant (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  article_id BIGINT UNSIGNED NOT NULL,
  type_intrant ENUM('SEMENCE','ENGRAIS','AMENDEMENT','TRAITEMENT','AUTRE') NOT NULL,
  composition TEXT NULL,
  observations TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (article_id),
  FOREIGN KEY (article_id) REFERENCES article (id)
) ENGINE=InnoDB;

-- ===== TERRAINS =====

CREATE TABLE type_sol (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  nom VARCHAR(100) NOT NULL,
  description TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (nom)
) ENGINE=InnoDB;

CREATE TABLE parcelle (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(30) NOT NULL,
  nom VARCHAR(150) NOT NULL,
  superficie_ha DECIMAL(12,4) NOT NULL,
  superficie_cultivable_ha DECIMAL(12,4) NULL,
  localisation TEXT NULL,
  latitude DECIMAL(9,6) NULL,
  longitude DECIMAL(9,6) NULL,
  type_sol_id BIGINT UNSIGNED NULL,
  mode_tenure ENUM('PROPRIETE','LOCATION','PRET','AUTRE') NULL,
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  observations TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, code),
  CHECK (superficie_ha > 0),
  CHECK (superficie_cultivable_ha IS NULL OR superficie_cultivable_ha BETWEEN 0 AND superficie_ha),
  CHECK ((latitude IS NULL AND longitude IS NULL) OR (latitude IS NOT NULL AND longitude IS NOT NULL)),
  CHECK (latitude BETWEEN -90 AND 90),
  CHECK (longitude BETWEEN -180 AND 180),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (type_sol_id) REFERENCES type_sol (id)
) ENGINE=InnoDB;

CREATE TABLE analyse_sol (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  parcelle_id BIGINT UNSIGNED NOT NULL,
  date_prelevement DATE NOT NULL,
  laboratoire VARCHAR(150) NULL,
  observations TEXT NULL,
  PRIMARY KEY (id),
  FOREIGN KEY (parcelle_id) REFERENCES parcelle (id)
) ENGINE=InnoDB;

CREATE TABLE resultat_analyse_sol (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  analyse_sol_id BIGINT UNSIGNED NOT NULL,
  parametre VARCHAR(100) NOT NULL,
  valeur DECIMAL(16,6) NOT NULL,
  unite_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  UNIQUE (analyse_sol_id, parametre),
  FOREIGN KEY (analyse_sol_id) REFERENCES analyse_sol (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id)
) ENGINE=InnoDB;

CREATE TABLE point_eau (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  type VARCHAR(50) NOT NULL,
  localisation TEXT NULL,
  capacite_m3 DECIMAL(18,3) NULL,
  PRIMARY KEY (id),
  CHECK (capacite_m3 IS NULL OR capacite_m3 >= 0),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE systeme_irrigation (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  parcelle_id BIGINT UNSIGNED NOT NULL,
  point_eau_id BIGINT UNSIGNED NULL,
  type ENUM('GOUTTE_A_GOUTTE','ASPERSION','GRAVITAIRE','MANUEL','AUTRE') NOT NULL,
  date_installation DATE NULL,
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  FOREIGN KEY (parcelle_id) REFERENCES parcelle (id),
  FOREIGN KEY (point_eau_id) REFERENCES point_eau (id)
) ENGINE=InnoDB;

-- ===== CULTURES =====

CREATE TABLE campagne_agricole (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  date_debut DATE NOT NULL,
  date_fin DATE NOT NULL,
  statut ENUM('PLANIFIEE','EN_COURS','CLOTUREE','ANNULEE') NOT NULL DEFAULT 'PLANIFIEE',
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, nom),
  CHECK (date_fin >= date_debut),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE cycle_culture (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  parcelle_id BIGINT UNSIGNED NOT NULL,
  campagne_id BIGINT UNSIGNED NULL,
  code VARCHAR(40) NOT NULL,
  variete_id BIGINT UNSIGNED NOT NULL,
  superficie_occupee_ha DECIMAL(12,4) NOT NULL,
  date_debut_prevue DATE NULL,
  date_debut_reelle DATE NULL,
  date_fin_prevue DATE NULL,
  date_fin_reelle DATE NULL,
  statut ENUM('PLANIFIE','EN_COURS','TERMINE','ANNULE') NOT NULL DEFAULT 'PLANIFIE',
  observations TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (parcelle_id, code),
  CHECK (superficie_occupee_ha > 0),
  CHECK (date_fin_prevue >= date_debut_prevue),
  CHECK (date_fin_reelle >= date_debut_reelle),
  FOREIGN KEY (parcelle_id) REFERENCES parcelle (id),
  FOREIGN KEY (campagne_id) REFERENCES campagne_agricole (id),
  FOREIGN KEY (variete_id) REFERENCES variete_vegetale (id)
) ENGINE=InnoDB;

CREATE TABLE prevision_recolte (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  cycle_culture_id BIGINT UNSIGNED NOT NULL,
  article_id BIGINT UNSIGNED NOT NULL,
  date_prevue DATE NOT NULL,
  quantite_prevue DECIMAL(18,3) NOT NULL,
  unite_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  CHECK (quantite_prevue > 0),
  FOREIGN KEY (cycle_culture_id) REFERENCES cycle_culture (id),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id)
) ENGINE=InnoDB;

CREATE TABLE type_operation (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  nom VARCHAR(100) NOT NULL,
  description TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (nom)
) ENGINE=InnoDB;

CREATE TABLE operation_agricole (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  cycle_culture_id BIGINT UNSIGNED NOT NULL,
  type_operation_id BIGINT UNSIGNED NOT NULL,
  date_prevue DATE NULL,
  debut_reel DATETIME(3) NULL,
  fin_reelle DATETIME(3) NULL,
  statut ENUM('PLANIFIEE','EN_COURS','TERMINEE','ANNULEE') NOT NULL DEFAULT 'PLANIFIEE',
  observations TEXT NULL,
  PRIMARY KEY (id),
  CHECK (fin_reelle >= debut_reel),
  FOREIGN KEY (cycle_culture_id) REFERENCES cycle_culture (id),
  FOREIGN KEY (type_operation_id) REFERENCES type_operation (id)
) ENGINE=InnoDB;

CREATE TABLE irrigation (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  operation_id BIGINT UNSIGNED NOT NULL,
  systeme_irrigation_id BIGINT UNSIGNED NULL,
  volume_m3 DECIMAL(18,3) NULL,
  duree_minutes INT UNSIGNED NULL,
  PRIMARY KEY (id),
  UNIQUE (operation_id),
  CHECK (volume_m3 IS NULL OR volume_m3 > 0),
  CHECK (duree_minutes IS NULL OR duree_minutes > 0),
  FOREIGN KEY (operation_id) REFERENCES operation_agricole (id),
  FOREIGN KEY (systeme_irrigation_id) REFERENCES systeme_irrigation (id)
) ENGINE=InnoDB;

CREATE TABLE observation_culture (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  cycle_culture_id BIGINT UNSIGNED NOT NULL,
  date_observation DATETIME(3) NOT NULL,
  type VARCHAR(50) NOT NULL,
  description TEXT NOT NULL,
  gravite ENUM('INFO','FAIBLE','MOYENNE','FORTE') NOT NULL DEFAULT 'INFO',
  auteur_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  FOREIGN KEY (cycle_culture_id) REFERENCES cycle_culture (id),
  FOREIGN KEY (auteur_id) REFERENCES utilisateur (id)
) ENGINE=InnoDB;

CREATE TABLE incident_culture (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  cycle_culture_id BIGINT UNSIGNED NOT NULL,
  type VARCHAR(50) NOT NULL,
  date_detection DATE NOT NULL,
  description TEXT NOT NULL,
  statut ENUM('OUVERT','EN_COURS','RESOLU') NOT NULL DEFAULT 'OUVERT',
  date_resolution DATE NULL,
  PRIMARY KEY (id),
  CHECK (date_resolution >= date_detection),
  FOREIGN KEY (cycle_culture_id) REFERENCES cycle_culture (id)
) ENGINE=InnoDB;

-- ===== PERSONNEL =====

CREATE TABLE travailleur (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  utilisateur_id BIGINT UNSIGNED NULL,
  nom VARCHAR(150) NOT NULL,
  telephone VARCHAR(30) NULL,
  type_engagement ENUM('PERMANENT','SAISONNIER','JOURNALIER','FAMILIAL','PRESTATAIRE') NOT NULL,
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, utilisateur_id),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (utilisateur_id) REFERENCES utilisateur (id)
) ENGINE=InnoDB;

CREATE TABLE equipe (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  responsable_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, nom),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (responsable_id) REFERENCES travailleur (id)
) ENGINE=InnoDB;

CREATE TABLE membre_equipe (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  equipe_id BIGINT UNSIGNED NOT NULL,
  travailleur_id BIGINT UNSIGNED NOT NULL,
  date_debut DATE NOT NULL,
  date_fin DATE NULL,
  PRIMARY KEY (id),
  UNIQUE (equipe_id, travailleur_id, date_debut),
  CHECK (date_fin >= date_debut),
  FOREIGN KEY (equipe_id) REFERENCES equipe (id),
  FOREIGN KEY (travailleur_id) REFERENCES travailleur (id)
) ENGINE=InnoDB;

CREATE TABLE affectation_operation (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  operation_id BIGINT UNSIGNED NOT NULL,
  travailleur_id BIGINT UNSIGNED NOT NULL,
  fonction VARCHAR(100) NULL,
  heures_prevues DECIMAL(10,2) NULL,
  PRIMARY KEY (id),
  UNIQUE (operation_id, travailleur_id),
  CHECK (heures_prevues >= 0),
  FOREIGN KEY (operation_id) REFERENCES operation_agricole (id),
  FOREIGN KEY (travailleur_id) REFERENCES travailleur (id)
) ENGINE=InnoDB;

CREATE TABLE temps_travail (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  operation_id BIGINT UNSIGNED NOT NULL,
  travailleur_id BIGINT UNSIGNED NOT NULL,
  date_travail DATE NOT NULL,
  heures DECIMAL(5,2) NOT NULL,
  tarif_horaire_applique DECIMAL(18,2) NOT NULL,
  devise CHAR(3) NOT NULL DEFAULT 'MGA',
  PRIMARY KEY (id),
  UNIQUE (operation_id, travailleur_id, date_travail),
  CHECK (heures > 0 AND heures <= 24),
  CHECK (tarif_horaire_applique >= 0),
  FOREIGN KEY (operation_id) REFERENCES operation_agricole (id),
  FOREIGN KEY (travailleur_id) REFERENCES travailleur (id)
) ENGINE=InnoDB;

-- ===== STOCKS =====

CREATE TABLE entrepot (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(30) NOT NULL,
  nom VARCHAR(100) NOT NULL,
  localisation TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, code),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE emplacement_stock (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  entrepot_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(30) NOT NULL,
  nom VARCHAR(100) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (entrepot_id, code),
  FOREIGN KEY (entrepot_id) REFERENCES entrepot (id)
) ENGINE=InnoDB;

CREATE TABLE lot_stock (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  article_id BIGINT UNSIGNED NOT NULL,
  numero_lot VARCHAR(80) NOT NULL,
  date_production DATE NULL,
  date_expiration DATE NULL,
  PRIMARY KEY (id),
  UNIQUE (article_id, numero_lot),
  UNIQUE (id, article_id),
  CHECK (date_expiration >= date_production),
  FOREIGN KEY (article_id) REFERENCES article (id)
) ENGINE=InnoDB;

CREATE TABLE mouvement_stock (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  article_id BIGINT UNSIGNED NOT NULL,
  lot_stock_id BIGINT UNSIGNED NULL,
  emplacement_source_id BIGINT UNSIGNED NULL,
  emplacement_destination_id BIGINT UNSIGNED NULL,
  quantite_base DECIMAL(18,3) NOT NULL,
  date_mouvement DATETIME(3) NOT NULL,
  motif ENUM('RECOLTE','ACHAT','VENTE','CONSOMMATION','TRANSFERT','INVENTAIRE','PERTE','RETOUR','TRANSFORMATION','PRODUCTION_ANIMALE','ANNULATION','INITIAL') NOT NULL,
  cle_idempotence VARCHAR(100) NOT NULL,
  annulation_de_id BIGINT UNSIGNED NULL,
  created_by BIGINT UNSIGNED NOT NULL,
  observations TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (cle_idempotence),
  UNIQUE (annulation_de_id),
  CHECK (quantite_base > 0),
  CHECK (emplacement_source_id IS NOT NULL OR emplacement_destination_id IS NOT NULL),
  CHECK (emplacement_source_id IS NULL OR emplacement_destination_id IS NULL OR emplacement_source_id <> emplacement_destination_id),
  FOREIGN KEY (lot_stock_id, article_id) REFERENCES lot_stock (id, article_id),
  INDEX (article_id, date_mouvement),
  INDEX (lot_stock_id, date_mouvement),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (lot_stock_id) REFERENCES lot_stock (id),
  FOREIGN KEY (emplacement_source_id) REFERENCES emplacement_stock (id),
  FOREIGN KEY (emplacement_destination_id) REFERENCES emplacement_stock (id),
  FOREIGN KEY (annulation_de_id) REFERENCES mouvement_stock (id),
  FOREIGN KEY (created_by) REFERENCES utilisateur (id)
) ENGINE=InnoDB;

CREATE TABLE inventaire (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  entrepot_id BIGINT UNSIGNED NOT NULL,
  date_inventaire DATETIME(3) NOT NULL,
  statut ENUM('BROUILLON','VALIDE','ANNULE') NOT NULL DEFAULT 'BROUILLON',
  responsable_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  FOREIGN KEY (entrepot_id) REFERENCES entrepot (id),
  FOREIGN KEY (responsable_id) REFERENCES utilisateur (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_inventaire (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  inventaire_id BIGINT UNSIGNED NOT NULL,
  article_id BIGINT UNSIGNED NOT NULL,
  lot_stock_id BIGINT UNSIGNED NULL,
  emplacement_id BIGINT UNSIGNED NOT NULL,
  quantite_theorique DECIMAL(18,3) NOT NULL,
  quantite_comptee DECIMAL(18,3) NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  CHECK (quantite_comptee >= 0),
  UNIQUE (mouvement_stock_id),
  FOREIGN KEY (lot_stock_id, article_id) REFERENCES lot_stock (id, article_id),
  FOREIGN KEY (inventaire_id) REFERENCES inventaire (id),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (lot_stock_id) REFERENCES lot_stock (id),
  FOREIGN KEY (emplacement_id) REFERENCES emplacement_stock (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

CREATE TABLE seuil_stock (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  entrepot_id BIGINT UNSIGNED NOT NULL,
  article_id BIGINT UNSIGNED NOT NULL,
  quantite_minimale DECIMAL(18,3) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (entrepot_id, article_id),
  CHECK (quantite_minimale >= 0),
  FOREIGN KEY (entrepot_id) REFERENCES entrepot (id),
  FOREIGN KEY (article_id) REFERENCES article (id)
) ENGINE=InnoDB;

-- ===== CULTURES =====

CREATE TABLE consommation_intrant (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  operation_id BIGINT UNSIGNED NOT NULL,
  intrant_id BIGINT UNSIGNED NOT NULL,
  quantite DECIMAL(18,3) NOT NULL,
  unite_id BIGINT UNSIGNED NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (mouvement_stock_id),
  CHECK (quantite > 0),
  FOREIGN KEY (operation_id) REFERENCES operation_agricole (id),
  FOREIGN KEY (intrant_id) REFERENCES intrant (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

-- ===== RECOLTES =====

CREATE TABLE classe_qualite (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(30) NOT NULL,
  nom VARCHAR(100) NOT NULL,
  description TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, code),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE recolte (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  cycle_culture_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(40) NOT NULL,
  date_recolte DATE NOT NULL,
  superficie_recoltee_ha DECIMAL(12,4) NULL,
  responsable_id BIGINT UNSIGNED NULL,
  statut ENUM('BROUILLON','VALIDEE','ANNULEE') NOT NULL DEFAULT 'BROUILLON',
  created_by BIGINT UNSIGNED NOT NULL,
  observations TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (cycle_culture_id, code),
  CHECK (superficie_recoltee_ha > 0),
  FOREIGN KEY (cycle_culture_id) REFERENCES cycle_culture (id),
  FOREIGN KEY (responsable_id) REFERENCES travailleur (id),
  FOREIGN KEY (created_by) REFERENCES utilisateur (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_recolte (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  recolte_id BIGINT UNSIGNED NOT NULL,
  article_id BIGINT UNSIGNED NOT NULL,
  quantite DECIMAL(18,3) NOT NULL,
  unite_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  CHECK (quantite > 0),
  FOREIGN KEY (recolte_id) REFERENCES recolte (id),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id)
) ENGINE=InnoDB;

CREATE TABLE lot_recolte (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  ligne_recolte_id BIGINT UNSIGNED NOT NULL,
  lot_stock_id BIGINT UNSIGNED NOT NULL,
  classe_qualite_id BIGINT UNSIGNED NULL,
  quantite_initiale_base DECIMAL(18,3) NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  UNIQUE (lot_stock_id),
  UNIQUE (mouvement_stock_id),
  CHECK (quantite_initiale_base > 0),
  FOREIGN KEY (ligne_recolte_id) REFERENCES ligne_recolte (id),
  FOREIGN KEY (lot_stock_id) REFERENCES lot_stock (id),
  FOREIGN KEY (classe_qualite_id) REFERENCES classe_qualite (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

CREATE TABLE operation_post_recolte (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  type ENUM('TRI','SECHAGE','NETTOYAGE','CONDITIONNEMENT','TRANSFORMATION','AUTRE') NOT NULL,
  date_debut DATETIME(3) NOT NULL,
  date_fin DATETIME(3) NULL,
  statut ENUM('BROUILLON','VALIDEE','ANNULEE') NOT NULL DEFAULT 'BROUILLON',
  observations TEXT NULL,
  PRIMARY KEY (id),
  CHECK (date_fin >= date_debut),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_post_recolte (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  operation_post_recolte_id BIGINT UNSIGNED NOT NULL,
  sens ENUM('ENTREE_PROCESSUS','SORTIE_PROCESSUS') NOT NULL,
  lot_stock_id BIGINT UNSIGNED NOT NULL,
  quantite_base DECIMAL(18,3) NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  CHECK (quantite_base > 0),
  UNIQUE (mouvement_stock_id),
  FOREIGN KEY (operation_post_recolte_id) REFERENCES operation_post_recolte (id),
  FOREIGN KEY (lot_stock_id) REFERENCES lot_stock (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

-- ===== PARTENAIRES =====

CREATE TABLE tiers (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(30) NOT NULL,
  nom VARCHAR(150) NOT NULL,
  type_personne ENUM('PHYSIQUE','MORALE') NOT NULL,
  telephone VARCHAR(30) NULL,
  email VARCHAR(190) NULL,
  adresse TEXT NULL,
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, code),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE role_tiers (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  tiers_id BIGINT UNSIGNED NOT NULL,
  role ENUM('CLIENT','FOURNISSEUR','PRESTATAIRE') NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (tiers_id, role),
  FOREIGN KEY (tiers_id) REFERENCES tiers (id)
) ENGINE=InnoDB;

-- ===== ACHATS =====

CREATE TABLE commande_achat (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  fournisseur_id BIGINT UNSIGNED NOT NULL,
  reference VARCHAR(40) NOT NULL,
  date_commande DATE NOT NULL,
  devise CHAR(3) NOT NULL DEFAULT 'MGA',
  statut ENUM('BROUILLON','CONFIRMEE','PARTIELLE','TERMINEE','ANNULEE') NOT NULL DEFAULT 'BROUILLON',
  observations TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, reference),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (fournisseur_id) REFERENCES tiers (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_commande_achat (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  commande_achat_id BIGINT UNSIGNED NOT NULL,
  article_id BIGINT UNSIGNED NOT NULL,
  quantite DECIMAL(18,3) NOT NULL,
  unite_id BIGINT UNSIGNED NOT NULL,
  prix_unitaire DECIMAL(18,2) NOT NULL,
  remise_pct DECIMAL(5,2) NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  CHECK (quantite > 0),
  CHECK (prix_unitaire >= 0),
  CHECK (remise_pct BETWEEN 0 AND 100),
  FOREIGN KEY (commande_achat_id) REFERENCES commande_achat (id),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id)
) ENGINE=InnoDB;

-- ===== VENTES =====

CREATE TABLE commande_vente (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  client_id BIGINT UNSIGNED NOT NULL,
  reference VARCHAR(40) NOT NULL,
  date_commande DATE NOT NULL,
  devise CHAR(3) NOT NULL DEFAULT 'MGA',
  statut ENUM('BROUILLON','CONFIRMEE','PARTIELLE','TERMINEE','ANNULEE') NOT NULL DEFAULT 'BROUILLON',
  observations TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, reference),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (client_id) REFERENCES tiers (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_commande_vente (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  commande_vente_id BIGINT UNSIGNED NOT NULL,
  article_id BIGINT UNSIGNED NOT NULL,
  quantite DECIMAL(18,3) NOT NULL,
  unite_id BIGINT UNSIGNED NOT NULL,
  prix_unitaire DECIMAL(18,2) NOT NULL,
  remise_pct DECIMAL(5,2) NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  CHECK (quantite > 0),
  CHECK (prix_unitaire >= 0),
  CHECK (remise_pct BETWEEN 0 AND 100),
  FOREIGN KEY (commande_vente_id) REFERENCES commande_vente (id),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id)
) ENGINE=InnoDB;

-- ===== ACHATS =====

CREATE TABLE reception_achat (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  commande_achat_id BIGINT UNSIGNED NOT NULL,
  reference VARCHAR(40) NOT NULL,
  date_reception DATETIME(3) NOT NULL,
  entrepot_id BIGINT UNSIGNED NOT NULL,
  statut ENUM('BROUILLON','VALIDEE','ANNULEE') NOT NULL DEFAULT 'BROUILLON',
  PRIMARY KEY (id),
  UNIQUE (commande_achat_id, reference),
  FOREIGN KEY (commande_achat_id) REFERENCES commande_achat (id),
  FOREIGN KEY (entrepot_id) REFERENCES entrepot (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_reception_achat (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  reception_id BIGINT UNSIGNED NOT NULL,
  ligne_commande_id BIGINT UNSIGNED NOT NULL,
  lot_stock_id BIGINT UNSIGNED NULL,
  quantite_recue DECIMAL(18,3) NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  CHECK (quantite_recue > 0),
  UNIQUE (mouvement_stock_id),
  FOREIGN KEY (reception_id) REFERENCES reception_achat (id),
  FOREIGN KEY (ligne_commande_id) REFERENCES ligne_commande_achat (id),
  FOREIGN KEY (lot_stock_id) REFERENCES lot_stock (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

-- ===== VENTES =====

CREATE TABLE livraison (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  commande_vente_id BIGINT UNSIGNED NOT NULL,
  reference VARCHAR(40) NOT NULL,
  date_livraison DATETIME(3) NOT NULL,
  adresse_livraison TEXT NULL,
  statut ENUM('BROUILLON','VALIDEE','ANNULEE') NOT NULL DEFAULT 'BROUILLON',
  PRIMARY KEY (id),
  UNIQUE (commande_vente_id, reference),
  FOREIGN KEY (commande_vente_id) REFERENCES commande_vente (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_livraison (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  livraison_id BIGINT UNSIGNED NOT NULL,
  ligne_commande_id BIGINT UNSIGNED NOT NULL,
  lot_stock_id BIGINT UNSIGNED NULL,
  quantite DECIMAL(18,3) NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  CHECK (quantite > 0),
  UNIQUE (mouvement_stock_id),
  FOREIGN KEY (livraison_id) REFERENCES livraison (id),
  FOREIGN KEY (ligne_commande_id) REFERENCES ligne_commande_vente (id),
  FOREIGN KEY (lot_stock_id) REFERENCES lot_stock (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

CREATE TABLE retour_vente (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  livraison_id BIGINT UNSIGNED NOT NULL,
  date_retour DATETIME(3) NOT NULL,
  motif TEXT NOT NULL,
  statut ENUM('BROUILLON','VALIDE','ANNULE') NOT NULL DEFAULT 'BROUILLON',
  PRIMARY KEY (id),
  FOREIGN KEY (livraison_id) REFERENCES livraison (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_retour_vente (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  retour_id BIGINT UNSIGNED NOT NULL,
  ligne_livraison_id BIGINT UNSIGNED NOT NULL,
  quantite DECIMAL(18,3) NOT NULL,
  disposition ENUM('REMISE_STOCK','QUARANTAINE','PERTE') NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  CHECK (quantite > 0),
  UNIQUE (mouvement_stock_id),
  FOREIGN KEY (retour_id) REFERENCES retour_vente (id),
  FOREIGN KEY (ligne_livraison_id) REFERENCES ligne_livraison (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

-- ===== FINANCES =====

CREATE TABLE facture (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  tiers_id BIGINT UNSIGNED NOT NULL,
  type ENUM('CLIENT','FOURNISSEUR','AVOIR_CLIENT','AVOIR_FOURNISSEUR') NOT NULL,
  reference VARCHAR(60) NOT NULL,
  reference_fournisseur VARCHAR(80) NULL,
  facture_origine_id BIGINT UNSIGNED NULL,
  date_emission DATE NOT NULL,
  date_echeance DATE NULL,
  devise CHAR(3) NOT NULL DEFAULT 'MGA',
  statut ENUM('BROUILLON','VALIDEE','ANNULEE') NOT NULL DEFAULT 'BROUILLON',
  observations TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, reference),
  CHECK (date_echeance >= date_emission),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (tiers_id) REFERENCES tiers (id),
  FOREIGN KEY (facture_origine_id) REFERENCES facture (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_facture (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  facture_id BIGINT UNSIGNED NOT NULL,
  article_id BIGINT UNSIGNED NULL,
  ligne_commande_achat_id BIGINT UNSIGNED NULL,
  ligne_commande_vente_id BIGINT UNSIGNED NULL,
  designation VARCHAR(255) NOT NULL,
  quantite DECIMAL(18,3) NOT NULL,
  unite_id BIGINT UNSIGNED NULL,
  prix_unitaire DECIMAL(18,2) NOT NULL,
  remise_pct DECIMAL(5,2) NOT NULL DEFAULT 0,
  taux_taxe DECIMAL(5,2) NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  CHECK (quantite > 0),
  CHECK (prix_unitaire >= 0),
  CHECK (remise_pct BETWEEN 0 AND 100),
  CHECK (taux_taxe BETWEEN 0 AND 100),
  CHECK (ligne_commande_achat_id IS NULL OR ligne_commande_vente_id IS NULL),
  FOREIGN KEY (facture_id) REFERENCES facture (id),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (ligne_commande_achat_id) REFERENCES ligne_commande_achat (id),
  FOREIGN KEY (ligne_commande_vente_id) REFERENCES ligne_commande_vente (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id)
) ENGINE=InnoDB;

CREATE TABLE compte_tresorerie (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  type ENUM('CAISSE','BANQUE','MOBILE_MONEY') NOT NULL,
  devise CHAR(3) NOT NULL DEFAULT 'MGA',
  solde_initial DECIMAL(18,2) NOT NULL,
  date_solde_initial DATE NOT NULL,
  actif BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, nom),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE paiement (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  compte_tresorerie_id BIGINT UNSIGNED NOT NULL,
  tiers_id BIGINT UNSIGNED NULL,
  sens ENUM('ENCAISSEMENT','DECAISSEMENT') NOT NULL,
  date_paiement DATETIME(3) NOT NULL,
  montant DECIMAL(18,2) NOT NULL,
  mode ENUM('ESPECES','VIREMENT','CHEQUE','MOBILE_MONEY','AUTRE') NOT NULL,
  reference VARCHAR(100) NULL,
  statut ENUM('BROUILLON','VALIDE','ANNULE') NOT NULL DEFAULT 'BROUILLON',
  PRIMARY KEY (id),
  CHECK (montant > 0),
  FOREIGN KEY (compte_tresorerie_id) REFERENCES compte_tresorerie (id),
  FOREIGN KEY (tiers_id) REFERENCES tiers (id)
) ENGINE=InnoDB;

CREATE TABLE affectation_paiement (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  paiement_id BIGINT UNSIGNED NOT NULL,
  facture_id BIGINT UNSIGNED NOT NULL,
  montant_affecte DECIMAL(18,2) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (paiement_id, facture_id),
  CHECK (montant_affecte > 0),
  FOREIGN KEY (paiement_id) REFERENCES paiement (id),
  FOREIGN KEY (facture_id) REFERENCES facture (id)
) ENGINE=InnoDB;

CREATE TABLE categorie_depense (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  description TEXT NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, nom),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE depense (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  categorie_id BIGINT UNSIGNED NOT NULL,
  date_depense DATE NOT NULL,
  montant DECIMAL(18,2) NOT NULL,
  devise CHAR(3) NOT NULL DEFAULT 'MGA',
  description TEXT NOT NULL,
  ligne_facture_id BIGINT UNSIGNED NULL,
  statut ENUM('BROUILLON','VALIDEE','ANNULEE') NOT NULL DEFAULT 'BROUILLON',
  PRIMARY KEY (id),
  CHECK (montant > 0),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (categorie_id) REFERENCES categorie_depense (id),
  FOREIGN KEY (ligne_facture_id) REFERENCES ligne_facture (id)
) ENGINE=InnoDB;

CREATE TABLE reglement_depense (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  depense_id BIGINT UNSIGNED NOT NULL,
  paiement_id BIGINT UNSIGNED NOT NULL,
  montant_affecte DECIMAL(18,2) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (depense_id, paiement_id),
  CHECK (montant_affecte > 0),
  FOREIGN KEY (depense_id) REFERENCES depense (id),
  FOREIGN KEY (paiement_id) REFERENCES paiement (id)
) ENGINE=InnoDB;

CREATE TABLE imputation_depense (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  depense_id BIGINT UNSIGNED NOT NULL,
  cycle_culture_id BIGINT UNSIGNED NOT NULL,
  montant_impute DECIMAL(18,2) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (depense_id, cycle_culture_id),
  CHECK (montant_impute > 0),
  FOREIGN KEY (depense_id) REFERENCES depense (id),
  FOREIGN KEY (cycle_culture_id) REFERENCES cycle_culture (id)
) ENGINE=InnoDB;

CREATE TABLE budget (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  campagne_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  devise CHAR(3) NOT NULL DEFAULT 'MGA',
  statut ENUM('BROUILLON','VALIDE','CLOTURE') NOT NULL DEFAULT 'BROUILLON',
  PRIMARY KEY (id),
  UNIQUE (campagne_id, nom),
  FOREIGN KEY (campagne_id) REFERENCES campagne_agricole (id)
) ENGINE=InnoDB;

CREATE TABLE ligne_budget (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  budget_id BIGINT UNSIGNED NOT NULL,
  categorie_depense_id BIGINT UNSIGNED NOT NULL,
  montant_prevu DECIMAL(18,2) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (budget_id, categorie_depense_id),
  CHECK (montant_prevu >= 0),
  FOREIGN KEY (budget_id) REFERENCES budget (id),
  FOREIGN KEY (categorie_depense_id) REFERENCES categorie_depense (id)
) ENGINE=InnoDB;

-- ===== MATERIEL =====

CREATE TABLE equipement (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(30) NOT NULL,
  nom VARCHAR(150) NOT NULL,
  type VARCHAR(80) NOT NULL,
  numero_serie VARCHAR(100) NULL,
  date_acquisition DATE NULL,
  statut ENUM('DISPONIBLE','EN_UTILISATION','EN_MAINTENANCE','HORS_SERVICE','CEDE') NOT NULL DEFAULT 'DISPONIBLE',
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, code),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE utilisation_equipement (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  equipement_id BIGINT UNSIGNED NOT NULL,
  operation_id BIGINT UNSIGNED NULL,
  debut DATETIME(3) NOT NULL,
  fin DATETIME(3) NULL,
  heures_utilisation DECIMAL(10,2) NULL,
  PRIMARY KEY (id),
  CHECK (fin >= debut),
  CHECK (heures_utilisation >= 0),
  FOREIGN KEY (equipement_id) REFERENCES equipement (id),
  FOREIGN KEY (operation_id) REFERENCES operation_agricole (id)
) ENGINE=InnoDB;

CREATE TABLE maintenance_equipement (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  equipement_id BIGINT UNSIGNED NOT NULL,
  date_prevue DATE NULL,
  date_realisation DATE NULL,
  description TEXT NOT NULL,
  statut ENUM('PLANIFIEE','EN_COURS','TERMINEE','ANNULEE') NOT NULL DEFAULT 'PLANIFIEE',
  depense_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  FOREIGN KEY (equipement_id) REFERENCES equipement (id),
  FOREIGN KEY (depense_id) REFERENCES depense (id)
) ENGINE=InnoDB;

CREATE TABLE consommation_carburant (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  equipement_id BIGINT UNSIGNED NOT NULL,
  utilisation_id BIGINT UNSIGNED NULL,
  date_consommation DATETIME(3) NOT NULL,
  quantite_litres DECIMAL(18,3) NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  CHECK (quantite_litres > 0),
  UNIQUE (mouvement_stock_id),
  FOREIGN KEY (equipement_id) REFERENCES equipement (id),
  FOREIGN KEY (utilisation_id) REFERENCES utilisation_equipement (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

-- ===== ELEVAGE =====

CREATE TABLE espece_animale (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  nom VARCHAR(100) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (nom)
) ENGINE=InnoDB;

CREATE TABLE race_animale (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  espece_animale_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (espece_animale_id, nom),
  FOREIGN KEY (espece_animale_id) REFERENCES espece_animale (id)
) ENGINE=InnoDB;

CREATE TABLE groupe_animaux (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  espece_animale_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(100) NOT NULL,
  mode_suivi ENUM('INDIVIDUEL','COLLECTIF') NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, nom),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (espece_animale_id) REFERENCES espece_animale (id)
) ENGINE=InnoDB;

CREATE TABLE animal (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  espece_animale_id BIGINT UNSIGNED NOT NULL,
  race_id BIGINT UNSIGNED NULL,
  identification VARCHAR(80) NOT NULL,
  sexe ENUM('MALE','FEMELLE','INCONNU') NOT NULL,
  date_naissance DATE NULL,
  mere_id BIGINT UNSIGNED NULL,
  pere_id BIGINT UNSIGNED NULL,
  statut ENUM('PRESENT','VENDU','DECEDE','SORTI') NOT NULL DEFAULT 'PRESENT',
  PRIMARY KEY (id),
  UNIQUE (exploitation_id, identification),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (espece_animale_id) REFERENCES espece_animale (id),
  FOREIGN KEY (race_id) REFERENCES race_animale (id),
  FOREIGN KEY (mere_id) REFERENCES animal (id),
  FOREIGN KEY (pere_id) REFERENCES animal (id)
) ENGINE=InnoDB;

CREATE TABLE appartenance_groupe (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  animal_id BIGINT UNSIGNED NOT NULL,
  groupe_id BIGINT UNSIGNED NOT NULL,
  date_entree DATE NOT NULL,
  date_sortie DATE NULL,
  PRIMARY KEY (id),
  UNIQUE (animal_id, groupe_id, date_entree),
  CHECK (date_sortie >= date_entree),
  FOREIGN KEY (animal_id) REFERENCES animal (id),
  FOREIGN KEY (groupe_id) REFERENCES groupe_animaux (id)
) ENGINE=InnoDB;

CREATE TABLE mouvement_cheptel (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  groupe_id BIGINT UNSIGNED NOT NULL,
  animal_id BIGINT UNSIGNED NULL,
  type ENUM('NAISSANCE','ACHAT','VENTE','DECES','TRANSFERT_ENTREE','TRANSFERT_SORTIE','INITIAL') NOT NULL,
  date_mouvement DATETIME(3) NOT NULL,
  nombre INT UNSIGNED NOT NULL,
  motif TEXT NULL,
  reference_transfert VARCHAR(80) NULL,
  PRIMARY KEY (id),
  CHECK (nombre > 0),
  CHECK (animal_id IS NULL OR nombre = 1),
  FOREIGN KEY (groupe_id) REFERENCES groupe_animaux (id),
  FOREIGN KEY (animal_id) REFERENCES animal (id)
) ENGINE=InnoDB;

CREATE TABLE alimentation_animale (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  groupe_id BIGINT UNSIGNED NOT NULL,
  article_id BIGINT UNSIGNED NOT NULL,
  date_distribution DATETIME(3) NOT NULL,
  quantite DECIMAL(18,3) NOT NULL,
  unite_id BIGINT UNSIGNED NOT NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  CHECK (quantite > 0),
  UNIQUE (mouvement_stock_id),
  FOREIGN KEY (groupe_id) REFERENCES groupe_animaux (id),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

CREATE TABLE intervention_sanitaire (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  animal_id BIGINT UNSIGNED NULL,
  groupe_id BIGINT UNSIGNED NULL,
  date_intervention DATETIME(3) NOT NULL,
  type VARCHAR(100) NOT NULL,
  produit_id BIGINT UNSIGNED NULL,
  dose DECIMAL(18,3) NULL,
  unite_dose_id BIGINT UNSIGNED NULL,
  intervenant VARCHAR(150) NULL,
  prochaine_date DATE NULL,
  observations TEXT NULL,
  PRIMARY KEY (id),
  CHECK ((animal_id IS NOT NULL AND groupe_id IS NULL) OR (animal_id IS NULL AND groupe_id IS NOT NULL)),
  CHECK (dose > 0),
  FOREIGN KEY (animal_id) REFERENCES animal (id),
  FOREIGN KEY (groupe_id) REFERENCES groupe_animaux (id),
  FOREIGN KEY (produit_id) REFERENCES article (id),
  FOREIGN KEY (unite_dose_id) REFERENCES unite (id)
) ENGINE=InnoDB;

CREATE TABLE reproduction (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  femelle_id BIGINT UNSIGNED NOT NULL,
  male_id BIGINT UNSIGNED NULL,
  date_saillie DATE NOT NULL,
  date_mise_bas_prevue DATE NULL,
  date_mise_bas_reelle DATE NULL,
  resultat ENUM('EN_ATTENTE','GESTATION_CONFIRMEE','NAISSANCE','ECHEC') NOT NULL DEFAULT 'EN_ATTENTE',
  observations TEXT NULL,
  PRIMARY KEY (id),
  CHECK (date_mise_bas_prevue >= date_saillie),
  CHECK (date_mise_bas_reelle >= date_saillie),
  CHECK (male_id IS NULL OR male_id <> femelle_id),
  FOREIGN KEY (femelle_id) REFERENCES animal (id),
  FOREIGN KEY (male_id) REFERENCES animal (id)
) ENGINE=InnoDB;

CREATE TABLE pesee_animal (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  animal_id BIGINT UNSIGNED NOT NULL,
  date_pesee DATETIME(3) NOT NULL,
  poids_kg DECIMAL(18,3) NOT NULL,
  PRIMARY KEY (id),
  CHECK (poids_kg > 0),
  FOREIGN KEY (animal_id) REFERENCES animal (id)
) ENGINE=InnoDB;

CREATE TABLE production_animale (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  animal_id BIGINT UNSIGNED NULL,
  groupe_id BIGINT UNSIGNED NULL,
  article_id BIGINT UNSIGNED NOT NULL,
  date_production DATETIME(3) NOT NULL,
  quantite DECIMAL(18,3) NOT NULL,
  unite_id BIGINT UNSIGNED NOT NULL,
  lot_stock_id BIGINT UNSIGNED NULL,
  mouvement_stock_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  CHECK ((animal_id IS NOT NULL AND groupe_id IS NULL) OR (animal_id IS NULL AND groupe_id IS NOT NULL)),
  CHECK (quantite > 0),
  UNIQUE (mouvement_stock_id),
  FOREIGN KEY (lot_stock_id, article_id) REFERENCES lot_stock (id, article_id),
  FOREIGN KEY (animal_id) REFERENCES animal (id),
  FOREIGN KEY (groupe_id) REFERENCES groupe_animaux (id),
  FOREIGN KEY (article_id) REFERENCES article (id),
  FOREIGN KEY (unite_id) REFERENCES unite (id),
  FOREIGN KEY (lot_stock_id) REFERENCES lot_stock (id),
  FOREIGN KEY (mouvement_stock_id) REFERENCES mouvement_stock (id)
) ENGINE=InnoDB;

-- ===== SUIVI =====

CREATE TABLE document (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  nom VARCHAR(255) NOT NULL,
  chemin_stockage VARCHAR(500) NOT NULL,
  type_mime VARCHAR(100) NOT NULL,
  taille_octets BIGINT UNSIGNED NOT NULL,
  auteur_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (auteur_id) REFERENCES utilisateur (id)
) ENGINE=InnoDB;

CREATE TABLE document_parcelle (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  document_id BIGINT UNSIGNED NOT NULL,
  parcelle_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (document_id, parcelle_id),
  FOREIGN KEY (document_id) REFERENCES document (id),
  FOREIGN KEY (parcelle_id) REFERENCES parcelle (id)
) ENGINE=InnoDB;

CREATE TABLE document_operation_agricole (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  document_id BIGINT UNSIGNED NOT NULL,
  operation_agricole_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (document_id, operation_agricole_id),
  FOREIGN KEY (document_id) REFERENCES document (id),
  FOREIGN KEY (operation_agricole_id) REFERENCES operation_agricole (id)
) ENGINE=InnoDB;

CREATE TABLE document_facture (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  document_id BIGINT UNSIGNED NOT NULL,
  facture_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (document_id, facture_id),
  FOREIGN KEY (document_id) REFERENCES document (id),
  FOREIGN KEY (facture_id) REFERENCES facture (id)
) ENGINE=InnoDB;

CREATE TABLE document_recolte (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  document_id BIGINT UNSIGNED NOT NULL,
  recolte_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (document_id, recolte_id),
  FOREIGN KEY (document_id) REFERENCES document (id),
  FOREIGN KEY (recolte_id) REFERENCES recolte (id)
) ENGINE=InnoDB;

CREATE TABLE document_animal (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  document_id BIGINT UNSIGNED NOT NULL,
  animal_id BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (document_id, animal_id),
  FOREIGN KEY (document_id) REFERENCES document (id),
  FOREIGN KEY (animal_id) REFERENCES animal (id)
) ENGINE=InnoDB;

CREATE TABLE alerte (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NOT NULL,
  type VARCHAR(80) NOT NULL,
  message TEXT NOT NULL,
  date_echeance DATETIME(3) NULL,
  priorite ENUM('FAIBLE','NORMALE','HAUTE','URGENTE') NOT NULL DEFAULT 'NORMALE',
  statut ENUM('OUVERTE','TRAITEE','ANNULEE') NOT NULL DEFAULT 'OUVERTE',
  PRIMARY KEY (id),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id)
) ENGINE=InnoDB;

CREATE TABLE notification (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  utilisateur_id BIGINT UNSIGNED NOT NULL,
  alerte_id BIGINT UNSIGNED NOT NULL,
  date_envoi DATETIME(3) NULL,
  date_lecture DATETIME(3) NULL,
  PRIMARY KEY (id),
  UNIQUE (utilisateur_id, alerte_id),
  FOREIGN KEY (utilisateur_id) REFERENCES utilisateur (id),
  FOREIGN KEY (alerte_id) REFERENCES alerte (id)
) ENGINE=InnoDB;

CREATE TABLE journal_audit (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  exploitation_id BIGINT UNSIGNED NULL,
  utilisateur_id BIGINT UNSIGNED NULL,
  action VARCHAR(80) NOT NULL,
  entite VARCHAR(100) NOT NULL,
  identifiant_entite BIGINT UNSIGNED NULL,
  date_action DATETIME(3) NOT NULL,
  changements JSON NULL,
  PRIMARY KEY (id),
  INDEX (exploitation_id, date_action),
  INDEX (entite, identifiant_entite),
  FOREIGN KEY (exploitation_id) REFERENCES exploitation (id),
  FOREIGN KEY (utilisateur_id) REFERENCES utilisateur (id)
) ENGINE=InnoDB;

-- Vue calculee : solde physique par article, lot et emplacement.
-- Toutes les ecritures de mouvement_stock sont definitives.
CREATE VIEW v_stock_disponible AS
SELECT article_id, lot_stock_id, emplacement_id, SUM(variation) AS quantite_disponible
FROM (
  SELECT article_id, lot_stock_id, emplacement_destination_id AS emplacement_id,
         quantite_base AS variation
  FROM mouvement_stock WHERE emplacement_destination_id IS NOT NULL
  UNION ALL
  SELECT article_id, lot_stock_id, emplacement_source_id AS emplacement_id,
         -quantite_base AS variation
  FROM mouvement_stock WHERE emplacement_source_id IS NOT NULL
) AS flux
GROUP BY article_id, lot_stock_id, emplacement_id;

-- Exemples d'unites ; aucune conversion entre dimensions incompatibles.
INSERT INTO unite (code, nom, dimension) VALUES
('KG', 'Kilogramme', 'MASSE'),
('T', 'Tonne', 'MASSE'),
('G', 'Gramme', 'MASSE'),
('L', 'Litre', 'VOLUME'),
('M3', 'Metre cube', 'VOLUME'),
('HA', 'Hectare', 'SURFACE'),
('M2', 'Metre carre', 'SURFACE'),
('PIECE', 'Piece', 'NOMBRE'),
('H', 'Heure', 'TEMPS');

INSERT INTO conversion_unite (unite_source_id, unite_cible_id, facteur)
SELECT s.id, d.id, 1000 FROM unite s CROSS JOIN unite d
WHERE s.code = 'T' AND d.code = 'KG';
INSERT INTO conversion_unite (unite_source_id, unite_cible_id, facteur)
SELECT s.id, d.id, 0.001 FROM unite s CROSS JOIN unite d
WHERE s.code = 'G' AND d.code = 'KG';
INSERT INTO conversion_unite (unite_source_id, unite_cible_id, facteur)
SELECT s.id, d.id, 1000 FROM unite s CROSS JOIN unite d
WHERE s.code = 'M3' AND d.code = 'L';
INSERT INTO conversion_unite (unite_source_id, unite_cible_id, facteur)
SELECT s.id, d.id, 10000 FROM unite s CROSS JOIN unite d
WHERE s.code = 'HA' AND d.code = 'M2';

INSERT INTO type_operation (nom) VALUES
('Preparation du sol'), ('Semis'), ('Repiquage'), ('Fertilisation'),
('Desherbage'), ('Traitement'), ('Irrigation');

-- Controle apres import :
-- SHOW TABLES;
-- SELECT COUNT(*) FROM information_schema.tables
-- WHERE table_schema = 'agrifarm' AND table_type = 'BASE TABLE'; -- 93
-- SELECT * FROM v_stock_disponible;

