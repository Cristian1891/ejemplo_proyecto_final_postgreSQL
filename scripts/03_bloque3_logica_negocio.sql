-- BLOQUE 3 - Funciones y procedimiento de negocio

CREATE OR REPLACE FUNCTION app.fn_calcular_descuento(
    p_subtotal NUMERIC,
    p_porcentaje NUMERIC
) RETURNS NUMERIC
LANGUAGE plpgsql IMMUTABLE STRICT AS $$
BEGIN
    IF p_porcentaje < 0 OR p_porcentaje > 100 THEN
        RAISE EXCEPTION 'El porcentaje debe estar entre 0 y 100';
    END IF;
    RETURN round(p_subtotal * p_porcentaje / 100.0, 2);
END;
$$;


SELECT app.fn_calcular_descuento(1000.00, 15);

CREATE OR REPLACE FUNCTION app.fn_calcular_total_venta(p_venta_id INT)
RETURNS NUMERIC
LANGUAGE sql STABLE AS $$
    SELECT COALESCE(SUM(subtotal),0)::numeric(12,2)
    FROM public.detalle_pedidos
    WHERE pedido_id = p_venta_id;
$$;

SELECT app.fn_calcular_descuento(250.50, 10) AS descuento_aplicado;



-- Registrar venta completa recibiendo los ítems como JSONB:
-- [{"producto_id":1,"cantidad":2},{"producto_id":3,"cantidad":1}]
CREATE OR REPLACE PROCEDURE app.sp_registrar_venta(
    IN p_cliente_id INT,
    IN p_sucursal_id INT,
    IN p_empleado_id INT,
    IN p_items JSONB,
    IN p_notas TEXT DEFAULT NULL,
    INOUT p_venta_id INT DEFAULT NULL
)
LANGUAGE plpgsql AS $$
DECLARE
    v_item JSONB;
    v_producto_id INT;
    v_cantidad INT;
    v_stock INT;
    v_precio NUMERIC(10,2);
    v_total NUMERIC(12,2) := 0;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.clientes WHERE cliente_id=p_cliente_id AND activo) THEN
        RAISE EXCEPTION 'Cliente inexistente o inactivo: %', p_cliente_id;
    ELSE
        IF NOT EXISTS (SELECT 1 FROM public.sucursales WHERE sucursal_id=p_sucursal_id AND activo) THEN
            RAISE EXCEPTION 'Sucursal inexistente o inactiva: %', p_sucursal_id;
        END IF;
    END IF;

    IF jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items)=0 THEN
        RAISE EXCEPTION 'Debe informar al menos un producto';
    END IF;

    INSERT INTO public.pedidos(cliente_id,sucursal_id,empleado_id,fecha_pedido,estado,total,notas)
    VALUES(p_cliente_id,p_sucursal_id,p_empleado_id,CURRENT_TIMESTAMP,'En proceso',0,p_notas)
    RETURNING pedido_id INTO p_venta_id;

    FOR v_item IN SELECT value FROM jsonb_array_elements(p_items)
    LOOP
        v_producto_id := (v_item->>'producto_id')::int;
        v_cantidad := (v_item->>'cantidad')::int;
        IF v_cantidad <= 0 THEN
            RAISE EXCEPTION 'Cantidad inválida para producto %', v_producto_id;
        END IF;

        SELECT stock, precio INTO v_stock, v_precio
        FROM public.productos
        WHERE producto_id=v_producto_id AND activo
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Producto inexistente o inactivo: %', v_producto_id;
        ELSIF v_stock IS NULL OR v_stock < v_cantidad THEN
            RAISE EXCEPTION 'Stock insuficiente para producto %. Disponible: %, solicitado: %',
                            v_producto_id, COALESCE(v_stock,0), v_cantidad;
        ELSE
            INSERT INTO public.detalle_pedidos(pedido_id,producto_id,cantidad,precio_unitario)
            VALUES(p_venta_id,v_producto_id,v_cantidad,v_precio);
            UPDATE public.productos SET stock=stock-v_cantidad WHERE producto_id=v_producto_id;
            v_total := v_total + v_cantidad*v_precio;
        END IF;
    END LOOP;

    UPDATE public.pedidos SET total=v_total, estado='Completado' WHERE pedido_id=p_venta_id;
EXCEPTION WHEN OTHERS THEN
    -- La excepción aborta la sentencia CALL. Si CALL se ejecuta dentro de BEGIN/COMMIT,
    -- el cliente debe ejecutar ROLLBACK. PostgreSQL garantiza atomicidad.
    RAISE;
END;
$$;

-- Prueba exitosa:
BEGIN;
CALL app.sp_registrar_venta(1,1,1,'[{"producto_id":1,"cantidad":1}]'::jsonb,'Venta de prueba',NULL);
COMMIT;

-- Prueba de error y rollback:
-- BEGIN;
-- CALL app.sp_registrar_venta(1,1,1,'[{"producto_id":1,"cantidad":999999}]'::jsonb,'Debe fallar',NULL);
-- ROLLBACK;
