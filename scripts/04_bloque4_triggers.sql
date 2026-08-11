-- BLOQUE 4 - Automatización con triggers

CREATE TABLE IF NOT EXISTS auditoria.ventas (
    auditoria_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    venta_id INT NOT NULL,
    operacion VARCHAR(10) NOT NULL,
    usuario_bd TEXT NOT NULL,
    fecha_evento TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    datos_nuevos JSONB
);

CREATE TABLE IF NOT EXISTS auditoria.cambios_precio (
    cambio_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    producto_id INT NOT NULL,
    precio_anterior NUMERIC(10,2),
    precio_nuevo NUMERIC(10,2),
    usuario_bd TEXT NOT NULL,
    fecha_evento TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE OR REPLACE FUNCTION auditoria.fn_auditar_nueva_venta()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp AS $$
BEGIN
    INSERT INTO auditoria.ventas(venta_id,operacion,usuario_bd,datos_nuevos)
    VALUES(NEW.pedido_id,'INSERT',session_user,to_jsonb(NEW));
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_ventas_after_insert ON public.pedidos;
CREATE TRIGGER trg_ventas_after_insert
AFTER INSERT ON public.pedidos
FOR EACH ROW EXECUTE FUNCTION auditoria.fn_auditar_nueva_venta();

CREATE OR REPLACE FUNCTION auditoria.fn_auditar_cambio_precio()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp AS $$
BEGIN
    IF NEW.precio IS DISTINCT FROM OLD.precio THEN
        INSERT INTO auditoria.cambios_precio(producto_id,precio_anterior,precio_nuevo,usuario_bd)
        VALUES(NEW.producto_id,OLD.precio,NEW.precio,session_user);
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_productos_after_update_precio ON public.productos;
CREATE TRIGGER trg_productos_after_update_precio
AFTER UPDATE OF precio ON public.productos
FOR EACH ROW EXECUTE FUNCTION auditoria.fn_auditar_cambio_precio();


-- Probar el cambio de precio
BEGIN;

UPDATE public.productos
SET precio = precio + 5
WHERE producto_id = 1;

SELECT *
FROM auditoria.cambios_precio
ORDER BY cambio_id DESC
LIMIT 1;

ROLLBACK;
commit;


-- Vista compleja insertable de forma controlada.
CREATE OR REPLACE VIEW app.vw_alta_venta_controlada AS
SELECT pe.pedido_id AS venta_id,
       pe.cliente_id, pe.sucursal_id, pe.empleado_id,
       pe.fecha_pedido AS fecha_venta, pe.estado, pe.notas
FROM public.pedidos pe
JOIN public.clientes c ON c.cliente_id=pe.cliente_id
JOIN public.sucursales s ON s.sucursal_id=pe.sucursal_id;

CREATE OR REPLACE FUNCTION app.fn_insertar_vista_venta()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp AS $$
DECLARE v_id INT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.clientes WHERE cliente_id=NEW.cliente_id AND activo) THEN
        RAISE EXCEPTION 'Cliente inválido o inactivo';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.sucursales WHERE sucursal_id=NEW.sucursal_id AND activo) THEN
        RAISE EXCEPTION 'Sucursal inválida o inactiva';
    END IF;
    INSERT INTO public.pedidos(cliente_id,sucursal_id,empleado_id,fecha_pedido,estado,total,notas)
    VALUES(NEW.cliente_id,NEW.sucursal_id,NEW.empleado_id,
           COALESCE(NEW.fecha_venta,CURRENT_TIMESTAMP),'En proceso',0,NEW.notas)
    RETURNING pedido_id INTO v_id;
    NEW.venta_id := v_id;
    NEW.estado := 'En proceso';
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_vw_venta_instead_insert ON app.vw_alta_venta_controlada;
CREATE TRIGGER trg_vw_venta_instead_insert
INSTEAD OF INSERT ON app.vw_alta_venta_controlada
FOR EACH ROW EXECUTE FUNCTION app.fn_insertar_vista_venta();




-- Probar el alta mediante la vista


-- AFTER registra una operación que ya fue aceptada por la tabla.
-- INSTEAD OF reemplaza el INSERT sobre la vista y permite validar y redirigirlo.
-- Pruebas:
-- UPDATE public.productos SET precio=precio+1 WHERE producto_id=1;
-- INSERT INTO app.vw_alta_venta_controlada(cliente_id,sucursal_id,empleado_id,fecha_venta,notas)
-- VALUES(1,1,1,CURRENT_TIMESTAMP,'Alta mediante vista');
-- SELECT * FROM auditoria.ventas ORDER BY auditoria_id DESC;
-- SELECT * FROM auditoria.cambios_precio ORDER BY cambio_id DESC;


BEGIN;

INSERT INTO app.vw_alta_venta_controlada(
    cliente_id,
    sucursal_id,
    empleado_id,
    fecha_venta,
    notas
)
VALUES (
    1,
    1,
    1,
    CURRENT_TIMESTAMP,
    'Venta creada desde la vista'
);

SELECT *
FROM public.pedidos
ORDER BY pedido_id DESC
LIMIT 1;

SELECT *
FROM auditoria.ventas
ORDER BY auditoria_id DESC
LIMIT 1;

ROLLBACK;
commit;
