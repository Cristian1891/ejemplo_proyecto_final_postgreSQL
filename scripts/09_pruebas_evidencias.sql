-- PRUEBAS Y EVIDENCIAS SUGERIDAS
-- Ejecutar por secciones y guardar capturas o exportar resultados.

-- E1 Objetos creados
SELECT table_schema,table_name,table_type FROM information_schema.tables
WHERE table_schema IN ('app','auditoria','dw','staging') ORDER BY table_schema,table_name;

-- E2 Vistas
SELECT * FROM app.vw_productos_activos LIMIT 10;
SELECT * FROM app.vw_ventas_detalladas LIMIT 10;

-- E3 Importación y rechazos
SELECT * FROM public.productos WHERE codigo_producto LIKE 'IMP-%';
SELECT * FROM public.clientes WHERE email LIKE '%importad%';
SELECT * FROM staging.rechazos_importacion;

-- E4 Funciones
SELECT app.fn_calcular_descuento(1000,10) AS descuento;
SELECT app.fn_calcular_total_venta((SELECT min(pedido_id) FROM public.pedidos)) AS total;

-- E5 Trigger precio
BEGIN;
UPDATE public.productos SET precio=precio+5 WHERE producto_id=1;
SELECT * FROM auditoria.cambios_precio ORDER BY cambio_id DESC LIMIT 1;
ROLLBACK;

-- E6 INSTEAD OF trigger
BEGIN;
INSERT INTO app.vw_alta_venta_controlada(cliente_id,sucursal_id,empleado_id,fecha_venta,notas)
VALUES(1,1,1,CURRENT_TIMESTAMP,'Prueba de trigger sobre vista');
SELECT * FROM auditoria.ventas ORDER BY auditoria_id DESC LIMIT 1;
ROLLBACK;

-- E7 Seguridad: ejecutar conectado como usr_vendedor_tienda; debe fallar.
-- DELETE FROM public.pedidos WHERE pedido_id=1;

-- E8 DW
SELECT COUNT(*) dimensiones FROM dw.dim_cliente;
SELECT COUNT(*) productos FROM dw.dim_producto;
SELECT COUNT(*) hechos FROM dw.hecho_ventas;
SELECT * FROM dw.etl_auditoria ORDER BY etl_id DESC;
