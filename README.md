# Proyecto Final PostgreSQL – Tienda

## Contenido
- `scripts/00_base_tienda_original.sql`: base proporcionada.
- `scripts/01...09`: bloques y pruebas.
- `scripts/script_completo_postgresql.sql`: orquestador para psql.
- `datos/`: ejemplos CSV y JSON.
- `diagramas/`: modelo ER y esquema estrella.
- `Documento_Tecnico_Proyecto_Final_PostgreSQL_Tienda.docx`.
- `Reporte_Analitico_Final_PostgreSQL_Tienda.docx`.

## Ejecución recomendada
1. Crear la base: `createdb -U postgres tienda`.
2. Entrar en la carpeta `scripts`.
3. Ejecutar `psql -U postgres -d tienda -f script_completo_postgresql.sql`.
4. Revisar antes los scripts 05, 06 y 07: crean roles o requieren configuración del servidor.
5. Generar capturas/logs según `evidencias/Guia_de_Evidencias.md`.

## Compatibilidad
El SQL principal usa características comunes de PostgreSQL 12+. El backup incremental con `pg_basebackup --incremental` requiere PostgreSQL 17 o posterior.

## Advertencia
Cambiar contraseñas y rutas. Ejecutar primero en un entorno de práctica.
