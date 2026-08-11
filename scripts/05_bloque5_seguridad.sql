-- BLOQUE 5 - Seguridad y control de acceso en PostgreSQL
-- Ejecutar con un usuario administrador. Cambiar contraseñas antes de usar.

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='rol_administrador_tienda') THEN CREATE ROLE rol_administrador_tienda NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='rol_vendedor_tienda') THEN CREATE ROLE rol_vendedor_tienda NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='rol_auditor_tienda') THEN CREATE ROLE rol_auditor_tienda NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='usr_admin_tienda') THEN CREATE ROLE usr_admin_tienda LOGIN PASSWORD 'Cambiar_Admin_2026!'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='usr_vendedor_tienda') THEN CREATE ROLE usr_vendedor_tienda LOGIN PASSWORD 'Cambiar_Vendedor_2026!'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='usr_auditor_tienda') THEN CREATE ROLE usr_auditor_tienda LOGIN PASSWORD 'Cambiar_Auditor_2026!'; END IF;
END $$;

GRANT CONNECT ON DATABASE tienda TO rol_administrador_tienda, rol_vendedor_tienda, rol_auditor_tienda;
GRANT USAGE ON SCHEMA public, app TO rol_administrador_tienda, rol_vendedor_tienda, rol_auditor_tienda;
GRANT USAGE ON SCHEMA auditoria TO rol_administrador_tienda, rol_auditor_tienda;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public, app, auditoria, dw, staging TO rol_administrador_tienda;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public, app, auditoria, dw, staging TO rol_administrador_tienda;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA app TO rol_administrador_tienda;
GRANT EXECUTE ON ALL PROCEDURES IN SCHEMA app TO rol_administrador_tienda;

-- Vendedor: lectura acotada y ejecución de la operación de venta.
REVOKE ALL ON ALL TABLES IN SCHEMA public, auditoria, staging, dw FROM rol_vendedor_tienda;
GRANT SELECT ON app.vw_productos_activos, app.vw_resumen_ventas TO rol_vendedor_tienda;
GRANT SELECT, INSERT ON app.vw_alta_venta_controlada TO rol_vendedor_tienda;
GRANT EXECUTE ON PROCEDURE app.sp_registrar_venta(INT,INT,INT,JSONB,TEXT,INT) TO rol_vendedor_tienda;

-- Auditor: solo lectura de negocio y evidencias, sin modificar datos.
REVOKE ALL ON ALL TABLES IN SCHEMA public, app, auditoria, staging, dw FROM rol_auditor_tienda;
GRANT SELECT ON ALL TABLES IN SCHEMA app, auditoria, dw TO rol_auditor_tienda;
GRANT SELECT ON public.clientes, public.productos, public.categorias, public.pedidos, public.detalle_pedidos TO rol_auditor_tienda;

GRANT rol_administrador_tienda TO usr_admin_tienda;
GRANT rol_vendedor_tienda TO usr_vendedor_tienda;
GRANT rol_auditor_tienda TO usr_auditor_tienda;

-- PostgreSQL no implementa DENY. El equivalente práctico es:
-- 1) no conceder el permiso; 2) REVOKE explícito; 3) evitar membresías que lo hereden.
REVOKE DELETE, TRUNCATE ON public.pedidos, public.detalle_pedidos FROM rol_vendedor_tienda;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON ALL TABLES IN SCHEMA public, app, auditoria, dw FROM rol_auditor_tienda;

-- Fallo controlado esperado al conectarse como usr_vendedor_tienda:
-- DELETE FROM public.pedidos WHERE pedido_id=1;
-- ERROR: permission denied for table pedidos

-- Comprobación de privilegios:
SELECT grantee, table_schema, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee IN ('rol_administrador_tienda','rol_vendedor_tienda','rol_auditor_tienda')
ORDER BY grantee, table_schema, table_name, privilege_type;
