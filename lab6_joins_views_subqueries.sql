USE bibliotheque;

SELECT e.ouvrage_id, a.nom, e.date_debut
FROM emprunt e
INNER JOIN abonne a ON e.abonne_id = a.id;

SELECT o.titre, MAX(e.date_debut) AS dernier_emprunt
FROM ouvrage o
LEFT JOIN emprunt e ON e.ouvrage_id = o.id
GROUP BY o.id, o.titre;

SELECT a.nom AS abonne, au.nom AS auteur
FROM abonne a
CROSS JOIN auteur au;


CREATE OR REPLACE VIEW vue_emprunts_par_abonne AS
SELECT a.id, a.nom, COUNT(e.ouvrage_id) AS total_emprunts
FROM abonne a
LEFT JOIN emprunt e ON e.abonne_id = a.id
GROUP BY a.id, a.nom;

SELECT * FROM vue_emprunts_par_abonne WHERE total_emprunts > 5;

SELECT o.titre,
  (SELECT COUNT(*) FROM emprunt e WHERE e.ouvrage_id = o.id) AS nb_emprunts
FROM ouvrage o;

SELECT nom, email
FROM abonne
WHERE id IN (
  SELECT abonne_id
  FROM emprunt
  GROUP BY abonne_id
  HAVING COUNT(*) > 3
);

SELECT a.nom,
  (SELECT o.titre
   FROM emprunt e2
   JOIN ouvrage o ON e2.ouvrage_id = o.id
   WHERE e2.abonne_id = a.id
   ORDER BY e2.date_debut
   LIMIT 1
  ) AS premier_titre
FROM abonne a;

CREATE OR REPLACE VIEW vue_emprunts_mensuels AS
SELECT YEAR(date_debut) AS annee,
       MONTH(date_debut) AS mois,
       COUNT(*) AS total_emprunts
FROM emprunt
GROUP BY annee, mois;


SELECT v.annee, v.mois, v.total_emprunts
FROM vue_emprunts_mensuels v
WHERE v.total_emprunts = (
  SELECT MAX(total_emprunts)
  FROM vue_emprunts_mensuels
  WHERE annee = v.annee
);

SELECT au.id, au.nom
FROM auteur au
LEFT JOIN ouvrage o ON o.auteur_id = au.id
WHERE o.id IS NULL;

CREATE OR REPLACE VIEW vue_abonnes_actifs_mensuels AS 
SELECT YEAR(e.date_debut) AS annee,
    MONTH(e.date_debut) AS mois, 
    COUNT(DISTINCT e.abonne_id) AS abonnes_actifs 
FROM emprunt e 
GROUP BY annee, mois; 

SELECT o.id, o.titre, 
	(SELECT a.nom 
     FROM emprunt e2 
     JOIN abonne a ON e2.abonne_id = a.id 
     WHERE e2.ouvrage_id = o.id 
     ORDER BY e2.date_debut DESC 
     LIMIT 1 
     ) AS dernier_abonne 
FROM ouvrage o;

WITH RECURSIVE calendrier AS ( 
    SELECT 2025 AS annee, 1 AS mois 
    UNION ALL 
    SELECT annee, mois + 1 FROM calendrier WHERE mois < 12 
    ),
base_emprunts_2025 AS ( 
	SELECT YEAR(e.date_debut) AS annee, 
          MONTH(e.date_debut) AS mois,
          e.abonne_id, e.ouvrage_id 
	FROM emprunt e
    WHERE YEAR(e.date_debut) = 2025 
),
indicateurs_mensuels AS ( 
	SELECT be.annee, be.mois, 
	     COUNT(*) AS total_emprunts, COUNT(DISTINCT be.abonne_id) AS abonnes_actifs 
         FROM base_emprunts_2025 be 
         GROUP BY be.annee, be.mois 
), 
ouvrages_mensuels AS ( 
     SELECT be.annee, be.mois, be.ouvrage_id, 
          COUNT(*) AS nb_emprunts 
          FROM base_emprunts_2025 be 
          GROUP BY be.annee, be.mois, be.ouvrage_id 
),
top_ouvrages_mensuels AS ( 
       SELECT om.annee, om.mois, o.titre, om.nb_emprunts, 
            ROW_NUMBER() OVER ( 
              PARTITION BY om.annee, om.mois 
              ORDER BY om.nb_emprunts DESC, om.ouvrage_id ASC 
			) AS rn 
		FROM ouvrages_mensuels om 
        JOIN ouvrage o ON o.id = om.ouvrage_id 
), 
top3_titres_mensuels AS ( 
        SELECT t.annee, t.mois, 
                  GROUP_CONCAT(t.titre ORDER BY t.nb_emprunts DESC SEPARATOR ', ') AS top3_ouvrages 
		FROM top_ouvrages_mensuels t 
	    WHERE t.rn <= 3 
		GROUP BY t.annee, t.mois 
), 
ouvrages_empruntes_mensuels AS ( 
        SELECT be.annee, be.mois, 
          COUNT(DISTINCT be.ouvrage_id) AS ouvrages_empruntes
		FROM base_emprunts_2025 be 
        GROUP BY be.annee, be.mois 
),
total_ouvrages AS (SELECT COUNT(*) AS total_ouvrages FROM ouvrage)          
SELECT c.annee, c.mois,
            COALESCE(im.total_emprunts, 0) AS total_emprunts, 
            COALESCE(im.abonnes_actifs, 0) AS abonnes_actifs, 
            CASE WHEN COALESCE(im.abonnes_actifs, 0) = 0 THEN 0
               ELSE ROUND(COALESCE(im.total_emprunts, 0) / im.abonnes_actifs, 2) 
		    END AS moyenne_par_abonne,
		    CASE WHEN (SELECT total_ouvrages FROM total_ouvrages) = 0 THEN 0 
               ELSE ROUND(COALESCE(oem.ouvrages_empruntes, 0) * 100 / (SELECT total_ouvrages FROM total_ouvrages), 2) 
			END AS pct_empruntes, 
            COALESCE(t3.top3_ouvrages, '') AS top3_ouvrages 
FROM calendrier c 
LEFT JOIN indicateurs_mensuels im ON im.annee = c.annee AND im.mois = c.mois 
LEFT JOIN ouvrages_empruntes_mensuels oem ON oem.annee = c.annee AND oem.mois = c.mois 
LEFT JOIN top3_titres_mensuels t3 ON t3.annee = c.annee AND t3.mois = c.mois 
ORDER BY c.annee, c.mois;