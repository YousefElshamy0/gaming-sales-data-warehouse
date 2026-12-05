-- =====================================================================
-- 00_setup.sql  (run ONCE as MySQL root / an admin account)
-- Creates the project database and a dedicated project user, and turns
-- on LOAD DATA LOCAL INFILE so the CSV files can be loaded.
-- Replace CHANGE_ME with a password of your choice (both lines), and put the
-- same password in config/mysql_dw.cnf (copy config/mysql_dw.example.cnf).
-- If dw_user already exists, change its password with ALTER USER instead.
-- =====================================================================
CREATE DATABASE IF NOT EXISTS dih_dw CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE USER IF NOT EXISTS 'dw_user'@'localhost' IDENTIFIED BY 'CHANGE_ME';
CREATE USER IF NOT EXISTS 'dw_user'@'127.0.0.1' IDENTIFIED BY 'CHANGE_ME';
GRANT ALL PRIVILEGES ON dih_dw.* TO 'dw_user'@'localhost';
GRANT ALL PRIVILEGES ON dih_dw.* TO 'dw_user'@'127.0.0.1';

-- Allow the client to send local CSV files to the server
SET PERSIST local_infile = 1;
