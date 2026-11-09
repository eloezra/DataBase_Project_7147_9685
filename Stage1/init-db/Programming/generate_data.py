"""Methode 2: generation Python de commandes INSERT SQL (03-generatedData.sql, 04-generatedLoans.sql)."""
from pathlib import Path
import random
random.seed(42)
P = Path(__file__).resolve().parent

with (P / "03-generatedData.sql").open("w", encoding="utf-8") as f:
    f.write("BEGIN;\n")
    # 20 000 membres : 15 000 etudiants, 5 000 professeurs
    for i in range(1, 20001):
        f.write(f"INSERT INTO library_member (member_id,university_id,registration_date,membership_status,borrowing_limit,membership_expiry) VALUES ({i},{100000+i},'2025-09-01','Active',{5 if i<=15000 else 10},'2028-09-01');\n")
    for i in range(1, 15001):
        f.write(f"INSERT INTO student (member_id,student_number,degree_program,year_of_study) VALUES ({i},'ST{i:06d}','Software Engineering',{1+i%4});\n")
    for i in range(15001, 20001):
        f.write(f"INSERT INTO professor (member_id,employee_number,academic_rank,department) VALUES ({i},'PR{i:06d}','Lecturer','Computer Science');\n")
    # 20 000 exemplaires physiques : 40 par livre
    for i in range(1, 501):
        for copy_no in range(1, 41):
            f.write(f"INSERT INTO book_copy (book_id,copy_no,acquisition_date,shelf_location,condition,status,purchase_price) VALUES ({i},{copy_no},'2025-01-15','S{i%20:02d}-R{copy_no%10:02d}','Good','Available',49.90);\n")
    f.write("COMMIT;\n")

# 5 000 emprunts (INSERT SQL, charges automatiquement par Docker)
# Les reservations sont importees a la main depuis Import_file/reservations.csv
with (P / "04-generatedLoans.sql").open("w", encoding="utf-8") as f:
    f.write("BEGIN;\n")
    for i in range(1, 5001):
        book_id = (i-1) % 500 + 1
        copy_no = (i-1) // 500 + 1  # exemplaires 1 a 10, un emprunt historique par exemplaire
        f.write(f"INSERT INTO loan (loan_id,member_id,book_id,copy_no,loan_date,due_date,return_date,renewal_count) VALUES ({i},{(i*13)%20000+1},{book_id},{copy_no},'2025-01-01','2025-01-22','2025-01-18',0);\n")
    f.write("COMMIT;\n")

print("Generated: 03-generatedData.sql, 04-generatedLoans.sql")
