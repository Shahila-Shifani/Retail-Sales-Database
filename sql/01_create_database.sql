-- 01_create_database.sql
-- Creates the database used by the rest of the scripts.
-- Safe to re-run: it does not drop anything. Table scripts handle their own cleanup.

CREATE DATABASE IF NOT EXISTS retail_data_warehouse
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE retail_data_warehouse;
