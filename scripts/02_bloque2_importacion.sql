-- BLOQUE 2 - Importación de productos CSV y clientes JSON
-- En psql, \copy lee archivos desde el equipo cliente. En pgAdmin puede usarse Import/Export.

CREATE TABLE IF NOT EXISTS staging.productos_csv (
    codigo_producto TEXT,
    nombre_producto TEXT,
    categoria TEXT,
    precio_texto TEXT,
    stock_texto TEXT,
    descripcion TEXT
);

CREATE TABLE IF NOT EXISTS staging.clientes_json (
    fila JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS staging.rechazos_importacion (
    rechazo_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    proceso VARCHAR(50) NOT NULL,
    datos JSONB NOT NULL,
    motivo TEXT NOT NULL,
    fecha_rechazo TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

TRUNCATE staging.productos_csv;

/*
 * El CSV debe representar un nuevo lote de productos que llega desde una fuente externa y que el Bloque 2 debe intentar importar. 
 * Los datos del primer script llamado 00_base_tienda_original.sql funcionan como información inicial de la base y como referencia para las validaciones.
 * productos_importar.csv simula un nuevo lote externo de productos que todavía debe ser validado e importado.
 */


-- Reemplazar la ruta por la ubicación real del archivo:
-- \copy staging.productos_csv FROM 'productos_importar.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY staging.productos_csv FROM 'C:\productos_importar.csv' 
WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

/*
O sino realizar lo siguiente:
Importar realmente productos_importar.csv con DBeaver
En DBeaver:
-Expandí Schemas → staging → Tables.
-Click derecho sobre productos_csv.
-Seleccioná Import Data.
-Elegí CSV.
-Seleccioná datos/productos_importar.csv.
-Encoding: UTF-8.
-Separador: coma.
-Revisá la asignación de columnas.
-Finalizá la importación.
*/


-- Carga alternativa reproducible con datos de muestra:

INSERT INTO staging.productos_csv VALUES
('IMP-001','Teclado Mecánico Importado','Electrónica','89.90','25','Teclado para demostración'),
('IMP-002','Silla Ergonómica Importada','Hogar y Decoracion','249.50','10','Silla para oficina'),
('IMP-002','Duplicado de prueba','Hogar','249.50','10','Debe rechazarse'),
('IMP-003','Producto precio inválido','Electrónica','ABC','7','Debe rechazarse');




/*
 * Si querés demostrar claramente una importación mediante COPY, la opción más sencilla es usar JSON Lines que se muestra a continuacion,
 * pero eso requiere que cada línea del archivo .json sea un objeto JSON completo. No debe tener corchetes [], y cada objeto debe estar separado por lineas
 * y sin comas de esta manera:
   {"nombre":"Elena","apellido":"Suárez","email":"elena.importada@email.com","telefono":"+541111111111","codigo_pais":"AR","ciudad":"Rosario","tipo_cliente":"Regular"}
   {"nombre":"Mario","apellido":"Paz","email":"mario.importado@email.com","telefono":"+56222222222","codigo_pais":"CL","ciudad":"Santiago","tipo_cliente":"Premium"}
   {"nombre":"Laura","apellido":"Vega","email":"laura.corporativa@email.com","telefono":"+51999999999","codigo_pais":"PE","ciudad":"Lima","tipo_cliente":"Corporativo"}
   {"nombre":"Sin","apellido":"País","email":"sinpais@email.com","telefono":"123","codigo_pais":"ZZ","ciudad":"Ciudad inexistente","tipo_cliente":"Regular"},
   {"nombre":"Tipo","apellido":"Inválido","email":"tipo.invalido@email.com","telefono":"+541144445555","codigo_pais":"AR","ciudad":"Buenos Aires","tipo_cliente":"Minorista"}
   {"nombre":"Correo","apellido":"Inválido","email":"correo-sin-arroba","telefono":"+541155556666","codigo_pais":"AR","ciudad":"Córdoba","tipo_cliente":"Regular"}
   {"nombre":"Catalina","apellido":"Torres","email":"catalina.torres10@email.com","telefono":"+5491112345678","codigo_pais":"CO","ciudad":"Bogotá","tipo_cliente":"Regular"}
 * 
 */
COPY staging.clientes_json(fila)
FROM 'C:/clientes_importar.json'
WITH (
    FORMAT text,
    ENCODING 'UTF8'
);

-- Importar JSON completo como un array mediante psql:
-- INSERT INTO staging.clientes_json(fila)
-- SELECT value FROM jsonb_array_elements(pg_read_file('/ruta/clientes_importar.json')::jsonb);
-- pg_read_file requiere privilegios de servidor. Alternativa práctica: cargar el JSON desde DBeaver/pgAdmin.

TRUNCATE staging.clientes_json;
INSERT INTO staging.clientes_json(fila) VALUES
('{"nombre":"Elena","apellido":"Suárez","email":"elena.importada@email.com","telefono":"+541111111111","codigo_pais":"AR","ciudad":"Rosario","tipo_cliente":"VIP"}'),
('{"nombre":"Mario","apellido":"Paz","email":"mario.importado@email.com","telefono":"+56222222222","codigo_pais":"CL","ciudad":"Santiago","tipo_cliente":"Corporativo"}'),
('{"nombre":"Sin","apellido":"Pais","email":"sinpais@email.com","telefono":"123","codigo_pais":"ZZ","ciudad":"X","tipo_cliente":"Minorista"}');

SELECT s.*, COUNT(*) OVER(PARTITION BY codigo_producto) AS repeticiones
 FROM staging.productos_csv s;

-- Validación y registro de rechazos CSV.
WITH evaluadas AS (
 SELECT s.*, COUNT(*) OVER(PARTITION BY codigo_producto) AS repeticiones
 FROM staging.productos_csv s
)
INSERT INTO staging.rechazos_importacion(proceso, datos, motivo)
SELECT 'PRODUCTOS_CSV', to_jsonb(e) - 'repeticiones',
       concat_ws('; ',
         CASE WHEN NULLIF(trim(codigo_producto),'') IS NULL THEN 'Código obligatorio' END,
         CASE WHEN NULLIF(trim(nombre_producto),'') IS NULL THEN 'Nombre obligatorio' END,
         CASE WHEN precio_texto !~ '^\d+(\.\d{1,2})?$' THEN 'Precio inválido' END,
         CASE WHEN stock_texto !~ '^\d+$' THEN 'Stock inválido' END,
         CASE WHEN repeticiones > 1 THEN 'Duplicado en archivo' END,
         CASE WHEN EXISTS (SELECT 1 FROM public.productos p WHERE p.codigo_producto=e.codigo_producto) THEN 'Código ya existente' END,
         CASE WHEN NOT EXISTS (SELECT 1 FROM public.categorias c WHERE lower(c.nombre_categoria)=lower(e.categoria)) THEN 'Categoría inexistente' END
       )
FROM evaluadas e
WHERE NULLIF(trim(codigo_producto),'') IS NULL
   OR NULLIF(trim(nombre_producto),'') IS NULL
   OR precio_texto !~ '^\d+(\.\d{1,2})?$'
   OR stock_texto !~ '^\d+$'
   OR repeticiones > 1
   OR EXISTS (SELECT 1 FROM public.productos p WHERE p.codigo_producto=e.codigo_producto)
   OR NOT EXISTS (SELECT 1 FROM public.categorias c WHERE lower(c.nombre_categoria)=lower(e.categoria));



SELECT s.*, COUNT(*) OVER(PARTITION BY codigo_producto) AS repeticiones
 FROM staging.productos_csv s



-- Insertar solo filas válidas y no duplicadas.
WITH evaluadas AS (
 SELECT s.*, COUNT(*) OVER(PARTITION BY codigo_producto) AS repeticiones
 FROM staging.productos_csv s
)
INSERT INTO public.productos(codigo_producto,nombre_producto,categoria_id,precio,stock,descripcion,activo)
SELECT e.codigo_producto, e.nombre_producto, c.categoria_id,
       e.precio_texto::numeric(10,2), e.stock_texto::int, e.descripcion, TRUE
FROM evaluadas e
JOIN public.categorias c ON lower(c.nombre_categoria)=lower(e.categoria)
WHERE e.repeticiones=1
  AND e.precio_texto ~ '^\d+(\.\d{1,2})?$'
  AND e.stock_texto ~ '^\d+$'
  AND NOT EXISTS (SELECT 1 FROM public.productos p WHERE p.codigo_producto=e.codigo_producto)
ON CONFLICT (codigo_producto) DO NOTHING;


INSERT INTO staging.rechazos_importacion(proceso,datos,motivo)
SELECT 'CLIENTES_JSON', fila,
       concat_ws('; ',
          CASE WHEN coalesce(fila->>'email','') !~ '^[^@]+@[^@]+\.[^@]+$' THEN 'Email inválido' END,
          CASE WHEN EXISTS(SELECT 1 FROM public.clientes c WHERE lower(c.email)=lower(fila->>'email')) THEN 'Email duplicado' END,
          CASE WHEN NOT EXISTS(SELECT 1 FROM public.paises p WHERE p.codigo_pais=upper(fila->>'codigo_pais')) THEN 'País inexistente' END,
          CASE WHEN NOT EXISTS(SELECT 1 FROM public.tipos_cliente t WHERE lower(t.nombre_tipo)=lower(fila->>'tipo_cliente')) THEN 'Tipo de cliente inexistente' END
       )
FROM staging.clientes_json
WHERE coalesce(fila->>'email','') !~ '^[^@]+@[^@]+\.[^@]+$'
   OR EXISTS(SELECT 1 FROM public.clientes c WHERE lower(c.email)=lower(fila->>'email'))
   OR NOT EXISTS(SELECT 1 FROM public.paises p WHERE p.codigo_pais=upper(fila->>'codigo_pais'))
   OR NOT EXISTS(SELECT 1 FROM public.tipos_cliente t WHERE lower(t.nombre_tipo)=lower(fila->>'tipo_cliente'));

INSERT INTO public.clientes(nombre,apellido,email,telefono,pais_id,ciudad,tipo_cliente_id,fecha_registro,activo)
SELECT trim(j.fila->>'nombre'), trim(j.fila->>'apellido'), lower(trim(j.fila->>'email')),
       trim(j.fila->>'telefono'), p.pais_id, trim(j.fila->>'ciudad'), t.tipo_cliente_id,
       CURRENT_DATE, TRUE
FROM staging.clientes_json j
JOIN public.paises p ON p.codigo_pais=upper(j.fila->>'codigo_pais')
JOIN public.tipos_cliente t ON lower(t.nombre_tipo)=lower(j.fila->>'tipo_cliente')
WHERE coalesce(j.fila->>'email','') ~ '^[^@]+@[^@]+\.[^@]+$'
ON CONFLICT (email) DO NOTHING;

SELECT * FROM staging.rechazos_importacion ORDER BY rechazo_id;
