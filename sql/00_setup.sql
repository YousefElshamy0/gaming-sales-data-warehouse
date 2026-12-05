-- =====================================================================
-- 00_setup.sql  (run ONCE as MySQL root / an admin account)
-- Creates the project database and a dedicated project user, and turns
-- on LOAD DATA LOCAL INFILE so the CSV files can be loaded.
--
-- Easiest way:  python setup.py   (asks for the root password, picks a
-- password for dw_user, fills in CHANGE_ME and writes config/mysql_dw.cnf).
--
-- Manual way: replace every CHANGE_ME below with a password of your choice,
-- run this script as root (e.g. in MySQL Workbench), and put the same
-- password in config/mysql_dw.cnf (copy config/mysql_dw.example.cnf).
-- The script is safe to run again: ALTER USER resets the password.
-- =====================================================================
CREATE DATABASE IF NOT EXISTS dih_dw CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE USER IF NOT EXISTS 'dw_user'@'localhost' IDENTIFIED BY 'CHANGE_ME';
CREATE USER IF NOT EXISTS 'dw_user'@'127.0.0.1' IDENTIFIED BY 'CHANGE_ME';
ALTER USER 'dw_user'@'localhost' IDENTIFIED BY 'CHANGE_ME';
ALTER USER 'dw_user'@'127.0.0.1' IDENTIFIED BY 'CHANGE_ME';
GRANT ALL PRIVILEGES ON dih_dw.* TO 'dw_user'@'localhost';
GRANT ALL PRIVILEGES ON dih_dw.* TO 'dw_user'@'127.0.0.1';

-- Allow the client to send local CSV files to the server
SET PERSIST local_infile = 1;
