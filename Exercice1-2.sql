CREATE DATABASE universite CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE universite;
CREATE TABLE etudiant (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nom           VARCHAR(100) NOT NULL,
  email         VARCHAR(255) NOT NULL,
  CONSTRAINT uq_etudiant_email UNIQUE (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


CREATE TABLE professeur (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nom           VARCHAR(100) NOT NULL,
  email         VARCHAR(255) NOT NULL,
  departement   VARCHAR(100) NOT NULL,
  CONSTRAINT uq_professeur_email UNIQUE (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


CREATE TABLE cours (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  titre         VARCHAR(200) NOT NULL,
  code          VARCHAR(50) NOT NULL,
  credits       TINYINT UNSIGNED NOT NULL, -- ex: 1..30
  CONSTRAINT uq_cours_code UNIQUE (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE enseignement (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  cours_id        INT UNSIGNED NOT NULL,
  professeur_id   INT UNSIGNED NULL,
  semestre        VARCHAR(20) NOT NULL,
  CONSTRAINT fk_enseignement_cours
    FOREIGN KEY (cours_id) REFERENCES cours(id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_enseignement_professeur
    FOREIGN KEY (professeur_id) REFERENCES professeur(id)
    ON UPDATE CASCADE ON DELETE SET NULL,

  CONSTRAINT uq_enseignement UNIQUE (cours_id, professeur_id, semestre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS inscription;

CREATE TABLE inscription (
  id                INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  etudiant_id       INT UNSIGNED NOT NULL,
  enseignement_id   INT UNSIGNED NOT NULL,
  date_inscription  DATE NOT NULL,
  CONSTRAINT fk_inscription_etudiant
    FOREIGN KEY (etudiant_id) REFERENCES etudiant(id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_inscription_enseignement
    FOREIGN KEY (enseignement_id) REFERENCES enseignement(id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT uq_etudiant_enseignement UNIQUE (etudiant_id, enseignement_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


CREATE TABLE examen (
  id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  inscription_id   INT UNSIGNED NOT NULL,
  date_examen      DATE NOT NULL,
  score            DECIMAL(5,2) NOT NULL,
  CONSTRAINT chk_score_range CHECK (score BETWEEN 0 AND 20),
  CONSTRAINT fk_examen_inscription
    FOREIGN KEY (inscription_id) REFERENCES inscription(id)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


INSERT INTO professeur (nom, email, departement) VALUES
  ('Dr. Karim', 'karim@univ.example', 'Informatique'),
  ('Dr. Yassine', 'yassine@univ.example', 'Mathématiques');

INSERT INTO cours (titre, code, credits) VALUES
  ('Programmation 1', 'CS101', 6),
  ('Structures de données', 'CS201', 6),
  ('Algèbre linéaire', 'MA101', 5);


INSERT INTO etudiant (nom, email) VALUES
  ('Alice', 'alice@student.example'),
  ('Nadia', 'nadia@student.example');

INSERT INTO enseignement (cours_id, professeur_id, semestre) VALUES
  ((SELECT id FROM cours WHERE code='CS101'),
   (SELECT id FROM professeur WHERE email='karim@univ.example'),
   '2025-Fall'),
  ((SELECT id FROM cours WHERE code='CS201'),
   (SELECT id FROM professeur WHERE email='yassine@univ.example'),
   '2026-Spring');


INSERT INTO inscription (etudiant_id, enseignement_id, date_inscription) VALUES
  ((SELECT id FROM etudiant WHERE email='alice@student.example'),
   (SELECT id FROM enseignement WHERE semestre='2025-Fall' AND cours_id=(SELECT id FROM cours WHERE code='CS101')),
   CURDATE()),
  ((SELECT id FROM etudiant WHERE email='nadia@student.example'),
   (SELECT id FROM enseignement WHERE semestre='2025-Fall' AND cours_id=(SELECT id FROM cours WHERE code='CS101')),
   CURDATE()),
  ((SELECT id FROM etudiant WHERE email='alice@student.example'),
   (SELECT id FROM enseignement WHERE semestre='2026-Spring' AND cours_id=(SELECT id FROM cours WHERE code='CS201')),
   CURDATE()),
  ((SELECT id FROM etudiant WHERE email='nadia@student.example'),
   (SELECT id FROM enseignement WHERE semestre='2026-Spring' AND cours_id=(SELECT id FROM cours WHERE code='CS201')),
   CURDATE());

INSERT INTO examen (inscription_id, date_examen, score) VALUES
  ((SELECT etudiant_id FROM inscription LIMIT 1), CURDATE(), 25);

INSERT INTO examen (inscription_id, date_examen, score)
SELECT etudiant_id, CURDATE(), 14.0 FROM inscription WHERE TRUE;


UPDATE examen e
JOIN inscription i ON e.inscription_id = i.etudiant_id
SET e.score = CASE
  WHEN i.etudiant_id = (SELECT id FROM etudiant WHERE email='alice@student.example') THEN 16.5
  ELSE 12.0
END;


SELECT e.nom, e.email
FROM etudiant e
JOIN inscription ins ON ins.etudiant_id = e.id
JOIN enseignement ens ON ens.id = ins.enseignement_id
JOIN cours c ON c.id = ens.cours_id
WHERE c.code = 'CS101';


SELECT nom, email
FROM professeur
WHERE departement = 'Informatique';

SELECT ins.*
FROM inscription ins
JOIN etudiant e ON e.id = ins.etudiant_id
WHERE e.nom = 'Alice'
ORDER BY ins.date_inscription DESC;


SELECT
  e.nom AS nom_etudiant,
  c.titre AS titre_cours,
  ens.semestre,
  ins.date_inscription
FROM inscription ins
JOIN etudiant e ON e.id = ins.etudiant_id
JOIN enseignement ens ON ens.id = ins.enseignement_id
JOIN cours c ON c.id = ens.cours_id;

SELECT
  e.id,
  e.nom,
  (
    SELECT COUNT(*)
    FROM inscription ins
    WHERE ins.etudiant_id = e.id
  ) AS nb_cours
FROM etudiant e;


CREATE OR REPLACE VIEW vue_etudiant_charges AS
SELECT
  e.id AS etudiant_id,
  e.nom AS nom_etudiant,
  COUNT(ins.enseignement_id) AS nb_inscriptions,
  COALESCE(SUM(c.credits), 0) AS somme_credits
FROM etudiant e
LEFT JOIN inscription ins ON ins.etudiant_id = e.id
LEFT JOIN enseignement ens ON ens.id = ins.enseignement_id
LEFT JOIN cours c ON c.id = ens.cours_id
GROUP BY e.id, e.nom;


SELECT
  c.code,
  c.titre,
  COUNT(ins.etudiant_id) AS nb_inscriptions
FROM cours c
LEFT JOIN enseignement ens ON ens.cours_id = c.id
LEFT JOIN inscription ins ON ins.enseignement_id = ens.id
GROUP BY c.id, c.code, c.titre;

SELECT
  c.code,
  c.titre,
  COUNT(ins.etudiant_id) AS nb_inscriptions
FROM cours c
LEFT JOIN enseignement ens ON ens.cours_id = c.id
LEFT JOIN inscription ins ON ins.enseignement_id = ens.id
GROUP BY c.id, c.code, c.titre
HAVING COUNT(ins.etudiant_id) > 10;


SELECT
  ens.semestre,
  ROUND(AVG(ex.score), 2) AS moyenne_score
FROM examen ex
JOIN inscription ins ON ins.etudiant_id = ex.inscription_id
JOIN enseignement ens ON ens.id = ins.enseignement_id
GROUP BY ens.semestre;


ALTER TABLE examen ADD COLUMN commentaire TEXT NULL AFTER score;



/Exercice1



SELECT e.nom AS nom_etudiant, c.titre AS titre_cours, ex.date_examen, ex.score
FROM examen ex
JOIN inscription ins ON ex.inscription_id = ins.id
JOIN etudiant e ON ins.etudiant_id = e.id
JOIN enseignement ens ON ins.enseignement_id = ens.id
JOIN cours c ON ens.cours_id = c.id;

SELECT e.id AS etudiant_id, e.nom, COUNT(ex.id) AS nb_examens
FROM etudiant e
LEFT JOIN inscription ins ON ins.etudiant_id = e.id
LEFT JOIN examen ex ON ex.inscription_id = ins.id
GROUP BY e.id, e.nom;

SELECT c.id AS cours_id, c.titre, COUNT(DISTINCT ins.etudiant_id) AS nb_etudiants
FROM cours c
RIGHT JOIN enseignement ens ON ens.cours_id = c.id
LEFT JOIN inscription ins ON ins.enseignement_id = ens.id
GROUP BY c.id, c.titre;

SELECT e.nom AS nom_etudiant, p.nom AS nom_professeur
FROM etudiant e
CROSS JOIN professeur p
LIMIT 20;

CREATE OR REPLACE VIEW vue_performances AS
SELECT e.id AS etudiant_id, e.nom,
       ROUND(AVG(ex.score), 2) AS moyenne_score
FROM etudiant e
LEFT JOIN inscription ins ON ins.etudiant_id = e.id
LEFT JOIN examen ex ON ex.inscription_id = ins.id
GROUP BY e.id, e.nom;

WITH top_cours AS (
  SELECT c.id AS cours_id, c.titre, c.credits,
         ROUND(AVG(ex.score), 2) AS moyenne_score
  FROM cours c
  JOIN enseignement ens ON ens.cours_id = c.id
  JOIN inscription ins ON ins.enseignement_id = ens.id
  JOIN examen ex ON ex.inscription_id = ins.id
  GROUP BY c.id, c.titre, c.credits
  ORDER BY moyenne_score DESC
  LIMIT 3
)

SELECT titre, credits, moyenne_score
FROM top_cours;
