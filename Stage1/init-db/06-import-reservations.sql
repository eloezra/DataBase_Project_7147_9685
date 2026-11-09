-- ============================================================
-- Methode 3 : import CSV des reservations
-- A executer a la main dans pgAdmin (Query Tool sur la base Elone),
-- apres l'initialisation Docker (membres et livres doivent exister).
-- ============================================================

COPY reservation
FROM '/docker-entrypoint-initdb.d/Import_file/reservations.csv'
WITH (FORMAT csv, HEADER true);

-- Verification : doit retourner 1000
SELECT count(*) FROM reservation;
