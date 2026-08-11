-- BLOQUE 6 - Guion de backup y recuperación PostgreSQL
-- Los comandos pg_dump, pg_restore, pg_basebackup y pg_combinebackup se ejecutan
-- en terminal del sistema operativo, no dentro del editor SQL.

--Ejecutar esto siguiendo este orden:
--Consultá la ruta que nos devuelve la ejecucion de la siguiente linea:
SHOW hba_file;
SELECT pg_reload_conf();
--Verifiquen también:
SHOW wal_level;
SHOW max_wal_senders;
-- wal_level tiene que devolver replica y max_wal_senders > 0
-- Para poder crear backups incrementales en PostgreSQL 18 deben consultar la variable summarize_wal
SHOW summarize_wal;
Si SHOW summarize_wal devuelve off, buscan el archivo que les muestre la ejecucion de la siguiente linea:
SHOW config_file;
Y agregan en el archivo postgresql.conf lo siguiente y lo guardan el archivo:
summarize_wal = on
Despues reinician el servicio de postgreSQL con el nombre postgresql-x64-18 en el administrador de tareas
Vuelven a ejecutar la linea:
SHOW summarize_wal;
Y les deberia mostrar on

-- Crear el usuario replicador antes de ejecutar el backup completo del cluster
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'replicador'
    ) THEN
        CREATE ROLE replicador
        WITH
            LOGIN
            REPLICATION
            PASSWORD 'CambiarPorUnaClaveSegura';
    END IF;
END
$$;

-- Verificar usuario creado:
SELECT
    rolname,
    rolcanlogin,
    rolreplication
FROM pg_roles
WHERE rolname = 'replicador';

-- 1) Backup lógico completo de la base tienda: 
-- (Recordar poner la ruta completa donde se va a generar el backup full y agregar en las variables de entorno del sistema la carpeta bin de postgreSQL)
-- pg_dump -h localhost -p 5433 -U postgres -F c -b -v -f backups/tienda_full.backup tienda


-- 2) Restauración lógica en una base separada:
-- createdb -h localhost -p 5433 -U postgres tienda_restore
-- pg_restore -h localhost -p 5433 -U postgres -d tienda_restore -v backups/tienda_full.backup


-- 3) Backup físico completo del clúster para PITR:
-- Requiere rol con REPLICATION, wal_level=replica y acceso en pg_hba.conf.
-- pg_basebackup -h localhost -p 5433 -U replicador -D backups/base_full -Fp -Xs -P
pg_basebackup -h localhost -p 5433 -U replicador -D "C:\Users\Pc\Desktop\Proyectos finales motores\Proyecto_final_postgresql\backups\base_full" -Fp -Xs -P

-- 4) Backup incremental (PostgreSQL 17 o posterior):
-- Debe estar activo summarize_wal=on y existir el backup_manifest del respaldo anterior.
-- pg_basebackup -h localhost -p 5433 -U replicador -D backups/base_inc_01 -Fp -Xs -P --incremental=backups/base_full/backup_manifest
-- Reconstrucción de un full sintético:
-- pg_combinebackup backups/base_full backups/base_inc_01 -o backups/base_reconstruida

pg_basebackup -h localhost -p 5433 -U replicador -D "C:\Users\Pc\Desktop\Proyectos finales motores\Proyecto_final_postgresql\backups\base_inc_01" -Fp -Xs -P --incremental="C:\Users\Pc\Desktop\Proyectos finales motores\Proyecto_final_postgresql\backups\base_full\backup_manifest"
--   --incremental=backups/base_full/backup_manifest


-- 5) Equivalente al transaction log backup: archivado continuo de WAL.
-- postgresql.conf (ejemplo en Linux):
-- wal_level = replica
-- archive_mode = on
-- archive_command = 'test ! -f /var/lib/postgresql/wal_archive/%f && cp %p /var/lib/postgresql/wal_archive/%f'
-- archive_timeout = 300
-- SELECT pg_reload_conf();
-- SELECT pg_switch_wal();

/*
En Windows:
Creá en Windows:
C:\pg_wal_archive
El usuario que ejecuta el servicio PostgreSQL debe tener permisos de escritura sobre esa carpeta.
2. Encontrar postgresql.conf
En DBeaver:
SHOW config_file;
Abrí el archivo indicado como administrador.
3. Configurarlo
Agregá o modificá:
wal_level = replica
archive_mode = on
archive_command = 'copy /Y "%p" "C:\\pg_wal_archive\\%f"'
archive_timeout = 300
4. Reiniciar PostgreSQL
Para activar:
archive_mode = on
no alcanza con:
SELECT pg_reload_conf();
Debés reiniciar el servicio PostgreSQL.
En Windows:
Presioná Windows + R.
Escribí services.msc.
Buscá postgresql-x64-18.
Clic derecho.
Seleccioná Reiniciar.
5. Verificar nuevamente
En DBeaver:
SHOW wal_level;
SHOW archive_mode;
SHOW archive_command;
SHOW archive_timeout;
Esperado:
replica
on
copy /Y "%p" "C:\pg_wal_archive\%f"
5min
6. Generar un WAL para probarlo
Primero realizá un cambio:
UPDATE public.productos
SET stock = stock + 1
WHERE producto_id = (
    SELECT MIN(producto_id)
    FROM public.productos
);
Después forzá el cierre del WAL actual:
SELECT pg_switch_wal();
Esperá unos segundos y consultá:
SELECT
    archived_count,
    failed_count,
    last_archived_wal,
    last_archived_time,
    last_failed_wal,
    last_failed_time
FROM pg_stat_archiver;
El resultado correcto debería mostrar:
archived_count mayor que cero.
last_archived_wal con un nombre de archivo.
last_archived_time con una fecha reciente.
failed_count igual a cero o sin nuevos fallos.
También revisá:
C:\pg_wal_archive
Deberían aparecer archivos con nombres semejantes a:
000000010000000000000009
00000001000000000000000A
*/


-- 6) Simulación de eliminación accidental (hacer después del backup):
BEGIN;
CREATE TABLE IF NOT EXISTS auditoria.prueba_recuperacion AS
SELECT pedido_id, cliente_id, fecha_pedido, estado, total FROM public.pedidos WHERE false;
TRUNCATE auditoria.prueba_recuperacion;
INSERT INTO auditoria.prueba_recuperacion
SELECT pedido_id, cliente_id, fecha_pedido, estado, total FROM public.pedidos WHERE pedido_id <= 5;
DELETE FROM public.detalle_pedidos WHERE pedido_id <= 5;
DELETE FROM public.pedidos WHERE pedido_id <= 5;
-- Para dejar el accidente confirmado: COMMIT;
-- Para la demostración sin dañar la base: ROLLBACK;
ROLLBACK;


-- 7) Validaciones posteriores:
SELECT COUNT(*) FROM public.clientes;
SELECT COUNT(*) FROM public.productos;
SELECT COUNT(*) FROM public.pedidos;
SELECT COUNT(*) FROM public.detalle_pedidos;
SELECT conname, convalidated FROM pg_constraint WHERE conrelid IN ('public.pedidos'::regclass,'public.detalle_pedidos'::regclass);



