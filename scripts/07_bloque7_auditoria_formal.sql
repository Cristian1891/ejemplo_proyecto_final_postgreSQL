-- BLOQUE 7 - Auditoría formal adaptada a PostgreSQL
-- pgAudit (extensión externa habitual). Requiere instalación/configuración del servidor. Por lo tanto lo omitimos y optamos por la 
-- auditoría funcional, portable y consultable por SQL


-- Parte A: auditoría funcional, portable y consultable por SQL.
CREATE TABLE IF NOT EXISTS auditoria.eventos_criticos (
    evento_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fecha_evento TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    usuario_sesion TEXT NOT NULL DEFAULT session_user,
    usuario_actual TEXT NOT NULL DEFAULT current_user,
    tipo_evento VARCHAR(40) NOT NULL,
    objeto TEXT,
    detalle JSONB,
    ip_cliente INET DEFAULT inet_client_addr(),
    aplicacion TEXT DEFAULT current_setting('application_name', true)
);

CREATE OR REPLACE FUNCTION auditoria.fn_auditar_delete_venta()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
BEGIN
  INSERT INTO auditoria.eventos_criticos(tipo_evento,objeto,detalle)
  VALUES('DELETE_VENTA','public.pedidos',to_jsonb(OLD));
  RETURN OLD;
END $$;
DROP TRIGGER IF EXISTS trg_pedidos_auditoria_delete ON public.pedidos;
CREATE TRIGGER trg_pedidos_auditoria_delete AFTER DELETE ON public.pedidos
FOR EACH ROW EXECUTE FUNCTION auditoria.fn_auditar_delete_venta();

-- PostgreSQL no posee un trigger SQL para GRANT ni para LOGIN fallido.
-- GRANT/REVOKE se auditan con pgAudit clase ROLE; logins fallidos quedan en el log del servidor.
-- Consultar configuración de logs:
SHOW log_directory;
SHOW log_filename;
SHOW log_connections;
SHOW log_disconnections;

-- Evidencias SQL de auditoría funcional:
SELECT * FROM auditoria.eventos_criticos ORDER BY fecha_evento DESC;
SELECT * FROM auditoria.ventas ORDER BY fecha_evento DESC;
SELECT * FROM auditoria.cambios_precio ORDER BY fecha_evento DESC;

-- Evidencias de privilegios actuales (complementa el log pgAudit de GRANT):
SELECT grantee, table_schema, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE table_schema IN ('public','app','auditoria','dw')
ORDER BY grantee, table_schema, table_name, privilege_type;

