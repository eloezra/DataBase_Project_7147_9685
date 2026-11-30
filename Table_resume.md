# University Library — Database README

## 1. BOOK — Livres

Représente un ouvrage du catalogue universitaire. Un livre peut posséder plusieurs exemplaires physiques.

| Attribut         | Type SQL     | Description                    |
| ---------------- | ------------ | ------------------------------ |
| **book_id (PK)** | INT          | Identifiant unique du livre    |
| isbn             | VARCHAR(13)  | Numéro ISBN, unique            |
| title            | VARCHAR(200) | Titre                          |
| author           | VARCHAR(150) | Auteur                         |
| publisher        | VARCHAR(100) | Maison d'édition               |
| publication_year | INT          | Année de publication           |
| category         | VARCHAR(50)  | Informatique, maths, physique… |
| language         | VARCHAR(30)  | Langue                         |
| edition          | INT          | Numéro d'édition               |

**Relation :** `BOOK` (1) — HAS_COPY — (N) `BOOK_COPY`.

## 2. BOOK_COPY — Exemplaires (entité faible)

Représente un exemplaire physique d'un livre. Son identification dépend du livre auquel il appartient.

| Attribut                    | Type SQL     | Description                            |
| --------------------------- | ------------ | -------------------------------------- |
| **copy_no (clé partielle)** | INT          | Numéro d'exemplaire au sein d'un livre |
| acquisition_date            | DATE         | Date d'acquisition                     |
| shelf_location              | VARCHAR(30)  | Emplacement dans la bibliothèque       |
| condition                   | VARCHAR(20)  | Neuf, bon, abîmé                       |
| status                      | VARCHAR(20)  | Disponible, emprunté, maintenance      |
| purchase_price              | DECIMAL(8,2) | Prix d'achat                           |

**Identifiant complet :** (`book_id`, `copy_no`).

**Relation :** `HAS_COPY` est une relation identifiante. `BOOK_COPY` est une entité faible.

## 3. LIBRARY_MEMBER — Membres de la bibliothèque

Représente une personne inscrite à la bibliothèque. C'est l'entité mère de `STUDENT` et `PROFESSOR`.

| Attribut           | Type SQL    | Description                           |
| ------------------ | ----------- | ------------------------------------- |
| **member_id (PK)** | INT         | Identifiant du membre                 |
| university_id      | INT         | Identifiant universitaire             |
| registration_date  | DATE        | Date d'inscription                    |
| membership_status  | VARCHAR(20) | Actif, suspendu, expiré               |
| borrowing_limit    | INT         | Nombre maximal de livres empruntables |
| membership_expiry  | DATE        | Date d'expiration de l'adhésion       |

**Héritage ISA :** `STUDENT` et `PROFESSOR` (spécialisation totale et disjointe).

## 4. STUDENT — Étudiants (sous-entité)

Représente un membre de la bibliothèque qui étudie à l'université.

| Attribut       | Type SQL     | Description             |
| -------------- | ------------ | ----------------------- |
| student_number | VARCHAR(20)  | Numéro étudiant, unique |
| degree_program | VARCHAR(100) | Programme d'études      |
| year_of_study  | INT          | Année d'études          |

**Identifiant hérité :** `member_id`, provenant de `LIBRARY_MEMBER`.

## 5. PROFESSOR — Professeurs (sous-entité)

Représente un membre de la bibliothèque qui enseigne à l'université.

| Attribut        | Type SQL     | Description               |
| --------------- | ------------ | ------------------------- |
| employee_number | VARCHAR(20)  | Numéro d'employé, unique  |
| academic_rank   | VARCHAR(50)  | Grade académique          |
| department      | VARCHAR(100) | Département universitaire |

**Identifiant hérité :** `member_id`, provenant de `LIBRARY_MEMBER`.

## 6. LOAN — Emprunts

Enregistre chaque emprunt d'un exemplaire physique par un membre de la bibliothèque.

| Attribut         | Type SQL  | Description              |
| ---------------- | --------- | ------------------------ |
| **loan_id (PK)** | INT       | Identifiant de l'emprunt |
| loan_date        | DATE      | Date d'emprunt           |
| due_date         | DATE      | Date limite de retour    |
| return_date      | DATE NULL | Date réelle de retour    |
| renewal_count    | INT       | Nombre de prolongations  |

**Relations :**

- `LIBRARY_MEMBER` (1) — BORROWS — (N) `LOAN`
- `BOOK_COPY` (1) — LOANS — (N) `LOAN`

## 7. RESERVATION — Réservations

Représente une demande de réservation d'un ouvrage par un membre.

| Attribut                | Type SQL    | Description                          |
| ----------------------- | ----------- | ------------------------------------ |
| **reservation_id (PK)** | INT         | Identifiant de réservation           |
| reservation_date        | TIMESTAMP   | Date et heure de réservation         |
| expiry_date             | DATE NULL   | Date limite de retrait               |
| status                  | VARCHAR(20) | En attente, prête, annulée, terminée |
| queue_position          | INT         | Position dans la file d'attente      |

**Relations :**

- `LIBRARY_MEMBER` (1) — MAKES_RESERVATION — (N) `RESERVATION`
- `BOOK` (1) — FOR_BOOK — (N) `RESERVATION`

## 8. FINE — Pénalités

Représente une pénalité financière liée à un emprunt (retard, perte ou détérioration).

| Attribut         | Type SQL     | Description                  |
| ---------------- | ------------ | ---------------------------- |
| **fine_id (PK)** | INT          | Identifiant de pénalité      |
| amount           | DECIMAL(8,2) | Montant                      |
| reason           | VARCHAR(30)  | Retard, perte, détérioration |
| issued_date      | DATE         | Date d'émission              |
| paid_date        | DATE NULL    | Date du paiement             |
| payment_status   | VARCHAR(20)  | Impayée, payée, annulée      |

**Relation :** `LOAN` (1) — GENERATES — (N) `FINE`.

---

# Commandes Docker

À exécuter depuis le dossier contenant `compose.yml`.

### Démarrer le projet

```
docker compose up -d
```

### Arrêter le projet

```
docker compose down
```

### Commandes utiles

| Commande                       | Description                                     |
| ------------------------------ | ----------------------------------------------- |
| `docker compose up -d`         | Démarrer les conteneurs en arrière-plan         |
| `docker compose down`          | Arrêter et supprimer les conteneurs             |
| `docker compose ps`            | Voir les conteneurs du projet                   |
| `docker compose logs -f`       | Consulter les logs en direct                    |
| `docker compose restart`       | Redémarrer les services                         |
| `docker compose up -d --build` | Reconstruire les images nécessaires et démarrer |
| `docker compose stop`          | Arrêter sans supprimer les conteneurs           |
| `docker compose start`         | Redémarrer les conteneurs arrêtés               |
| `docker compose down -v`       | Supprimer les conteneurs et leurs volumes       |

**Attention :** `docker compose down -v` peut supprimer les données PostgreSQL stockées dans les volumes. À utiliser uniquement pour réinitialiser le projet.