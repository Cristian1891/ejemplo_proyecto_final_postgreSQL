-- PROYECTO FINAL POSTGRESQL - TIENDA
-- Ejecutar desde psql ubicado en la carpeta scripts:
-- \i script_completo_postgresql.sql
-- Primero crea y carga la base original. Si ya existe, omitir la primera línea.
\ir 00_base_tienda_original.sql
\ir 01_bloque1_oltp.sql
\ir 02_bloque2_importacion.sql
\ir 03_bloque3_logica_negocio.sql
\ir 04_bloque4_triggers.sql
\ir 05_bloque5_seguridad.sql
-- 06 y 07 contienen instrucciones administrativas y deben revisarse antes de ejecutar.
\ir 07_bloque7_auditoria_formal.sql
\ir 08_bloque8_datawarehouse.sql
\ir 09_pruebas_evidencias.sql
