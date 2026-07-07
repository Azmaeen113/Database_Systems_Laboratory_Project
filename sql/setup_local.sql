-- Create app schema user (run as SYSDBA: sqlplus / as sysdba @setup_local.sql)
-- Oracle XE 11g local setup for MarketPlace KUET

WHENEVER SQLERROR CONTINUE

DROP USER marketplace CASCADE;

WHENEVER SQLERROR EXIT SQL.SQLCODE

CREATE USER marketplace IDENTIFIED BY marketplace
  DEFAULT TABLESPACE users
  TEMPORARY TABLESPACE temp
  QUOTA UNLIMITED ON users;

GRANT CONNECT, RESOURCE TO marketplace;
GRANT CREATE VIEW TO marketplace;
GRANT CREATE MATERIALIZED VIEW TO marketplace;
GRANT CREATE PROCEDURE TO marketplace;
GRANT CREATE TRIGGER TO marketplace;
GRANT CREATE SEQUENCE TO marketplace;
GRANT CREATE TABLE TO marketplace;
GRANT QUERY REWRITE TO marketplace;

-- Allow login without expired password issues
ALTER USER marketplace ACCOUNT UNLOCK;

PROMPT Marketplace user created. Password: marketplace
EXIT;
