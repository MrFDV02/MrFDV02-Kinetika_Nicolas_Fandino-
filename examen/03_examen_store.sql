-- ============================================================
-- 1. DML - cambios del 30 de noviembre
-- ============================================================

-- 1.1 Reabastecimiento de las 7:00 a. m.
DROP TABLE IF EXISTS tmp_llegadas;
CREATE TEMP TABLE tmp_llegadas AS
SELECT b.id AS branch_id, p.id AS product_id, v.sede, v.sku, v.unidades
FROM (VALUES
    ('Kinetika Cabecera',   'SUP-WHEY-1K',  10),
    ('Kinetika El Poblado', 'BEB-PROT-330', 12),
    ('Kinetika El Poblado', 'ROP-CAMI-DRY',  6),
    (U&'Kinetika Ca\00F1averal', 'SUP-PRE-300', 4)
) AS v (sede, sku, unidades)
JOIN org.branches b ON b.name = v.sede
JOIN store.products p ON p.sku = v.sku;

-- Antes
SELECT t.sede, t.sku, t.unidades AS llegaron, bs.quantity AS stock_antes
FROM tmp_llegadas t
LEFT JOIN store.branch_stock bs ON bs.branch_id = t.branch_id AND bs.product_id = t.product_id
ORDER BY t.sede, t.sku;

UPDATE store.branch_stock bs
SET quantity = bs.quantity + t.unidades
FROM tmp_llegadas t
WHERE bs.branch_id = t.branch_id
  AND bs.product_id = t.product_id;

INSERT INTO store.branch_stock (quantity, branch_id, product_id)
SELECT t.unidades, t.branch_id, t.product_id
FROM tmp_llegadas t
WHERE NOT EXISTS (
    SELECT 1
    FROM store.branch_stock bs
    WHERE bs.branch_id = t.branch_id
      AND bs.product_id = t.product_id
);

INSERT INTO store.stock_movements (moved_at, movement_type, quantity, reason, branch_stock_id)
SELECT TIMESTAMP '2026-11-30 07:00', 'REABASTECIMIENTO', t.unidades,
       'Llegada de mercancia del proveedor', bs.id
FROM tmp_llegadas t
JOIN store.branch_stock bs ON bs.branch_id = t.branch_id AND bs.product_id = t.product_id;

-- Despues
SELECT t.sede, t.sku, t.unidades AS llegaron, bs.quantity AS stock_despues
FROM tmp_llegadas t
JOIN store.branch_stock bs ON bs.branch_id = t.branch_id AND bs.product_id = t.product_id
ORDER BY t.sede, t.sku;

DROP TABLE tmp_llegadas;

-- 1.2 Cancelacion del pedido KS-1058
-- Antes
SELECT o.order_number, o.status, o.delivered_at
FROM store.orders o
WHERE o.order_number = 'KS-1058';

UPDATE store.orders
SET status = 'CANCELADO'
WHERE order_number = 'KS-1058';

-- Despues
SELECT o.order_number, o.status, o.delivered_at
FROM store.orders o
WHERE o.order_number = 'KS-1058';

-- 1.3 Errores provocados
-- a) CHECK "si y solo si" (RT-04): marcar ENTREGADO un pedido sin fecha de entrega.
-- UPDATE store.orders SET status = 'ENTREGADO' WHERE order_number = 'KS-1059';
-- ERROR:  new row for relation "orders" violates check constraint "orders_check"

-- b) UNIQUE (RT-02): un segundo renglon de inventario para el mismo producto y sede.
-- INSERT INTO store.branch_stock (quantity, branch_id, product_id)
-- SELECT 1, bs.branch_id, bs.product_id FROM store.branch_stock bs ORDER BY bs.id LIMIT 1;
-- ERROR:  duplicate key value violates unique constraint "branch_stock_branch_id_product_id_key"

-- 1.4 Conteo final por tabla
SELECT 'store.products' AS tabla, COUNT(*) AS filas FROM store.products
UNION ALL SELECT 'store.branch_stock', COUNT(*) FROM store.branch_stock
UNION ALL SELECT 'store.orders', COUNT(*) FROM store.orders
UNION ALL SELECT 'store.order_items', COUNT(*) FROM store.order_items
UNION ALL SELECT 'store.stock_movements', COUNT(*) FROM store.stock_movements;

SELECT o.status AS estado, COUNT(*) AS pedidos
FROM store.orders o
GROUP BY o.status
ORDER BY o.status;

-- ============================================================
-- 2. DQL
-- ============================================================

-- Consulta 1. Cuanto vendio cada sede en noviembre
-- Negocio: comparar las sedes, incluida la que todavia no vende (Provenza).
-- Tecnica: LEFT JOIN con los filtros del mes dentro del ON (si fueran un
-- WHERE, Provenza desapareceria) + GROUP BY + COALESCE para los ceros.
SELECT
    b.name AS sede,
    COUNT(DISTINCT o.id) AS pedidos_entregados,
    COALESCE(SUM(oi.quantity), 0) AS unidades_vendidas,
    ROUND(COALESCE(SUM(oi.quantity * oi.unit_price), 0), 2) AS total_vendido
FROM org.branches b
LEFT JOIN store.orders o
       ON o.branch_id = b.id
      AND o.status = 'ENTREGADO'
      AND o.delivered_at >= '2026-11-01' AND o.delivered_at < '2026-12-01'
LEFT JOIN store.order_items oi ON oi.order_id = o.id
GROUP BY b.id, b.name
ORDER BY total_vendido DESC, b.name;

-- Consulta 2. Que productos lideran cada categoria
-- Negocio: puesto de cada producto vendido dentro de su categoria, segun
-- unidades, y cuanto pesa en el total de su categoria.
-- Tecnica: CTE + funcion de ventana DENSE_RANK() (los empates comparten
-- puesto y no se salta el siguiente) + SUM() OVER (PARTITION BY categoria)
-- para el porcentaje. ORDER BY categoria usa el orden del tipo ENUM.
WITH ventas AS (
    SELECT p.category, p.sku, p.name,
           SUM(oi.quantity) AS unidades,
           SUM(oi.quantity * oi.unit_price) AS total
    FROM store.order_items oi
    JOIN store.orders o ON o.id = oi.order_id
    JOIN store.products p ON p.id = oi.product_id
    WHERE o.status = 'ENTREGADO'
      AND o.delivered_at >= '2026-11-01' AND o.delivered_at < '2026-12-01'
    GROUP BY p.id, p.category, p.sku, p.name
)
SELECT
    v.category AS categoria,
    DENSE_RANK() OVER (PARTITION BY v.category ORDER BY v.unidades DESC) AS puesto,
    v.sku,
    v.name AS producto,
    v.unidades,
    ROUND(v.total, 2) AS total_vendido,
    ROUND(100.0 * v.total / SUM(v.total) OVER (PARTITION BY v.category), 2) AS participacion_pct
FROM ventas v
ORDER BY v.category, puesto, v.sku;

-- Consulta 3. Que se nos va a acabar
-- Negocio: que pedir al proveedor. Por renglon de inventario de un producto
-- activo: unidades actuales, comprometidas en pedidos PENDIENTE de esa sede
-- (de cualquier fecha) y disponibles; solo los que quedan con menos de 3.
-- Tecnica: CTE + subconsulta correlacionada (suma lo comprometido de cada
-- sede y producto) y el filtro sobre el calculo en la consulta de afuera.
WITH inventario AS (
    SELECT
        b.name AS sede,
        p.sku,
        p.name AS producto,
        bs.quantity AS stock_actual,
        COALESCE((
            SELECT SUM(oi.quantity)
            FROM store.order_items oi
            JOIN store.orders o ON o.id = oi.order_id
            WHERE o.status = 'PENDIENTE'
              AND o.branch_id = bs.branch_id
              AND oi.product_id = bs.product_id
        ), 0) AS comprometido
    FROM store.branch_stock bs
    JOIN org.branches b ON b.id = bs.branch_id
    JOIN store.products p ON p.id = bs.product_id
    WHERE p.is_active
)
SELECT
    i.sede,
    i.sku,
    i.producto,
    i.stock_actual,
    i.comprometido,
    i.stock_actual - i.comprometido AS disponible
FROM inventario i
WHERE i.stock_actual - i.comprometido < 3
ORDER BY disponible, i.sede, i.sku;

-- Consulta 4. Desde donde compran los socios
-- Negocio: saber si vale la pena soportar la version vieja de la app.
-- Pedidos HECHOS en noviembre (por fecha de pedido) que no esten cancelados,
-- por sistema operativo y version: pedidos, cuantos con cupon y su valor.
-- Tecnica: GROUP BY (los pedidos web tienen version NULL y GROUP BY los
-- agrupa en su propio grupo) + COUNT(DISTINCT ...) FILTER para contar
-- pedidos sin repetirlos por renglon.
SELECT
    o.app_os AS sistema,
    o.app_version AS version_app,
    COUNT(DISTINCT o.id) AS pedidos,
    COUNT(DISTINCT o.id) FILTER (WHERE o.coupon_code IS NOT NULL) AS con_cupon,
    ROUND(COALESCE(SUM(oi.quantity * oi.unit_price), 0), 2) AS valor_pedidos
FROM store.orders o
LEFT JOIN store.order_items oi ON oi.order_id = o.id
WHERE o.status <> 'CANCELADO'
  AND o.ordered_at >= '2026-11-01' AND o.ordered_at < '2026-12-01'
GROUP BY o.app_os, o.app_version
ORDER BY o.app_os, o.app_version;

-- Consulta 5. Que productos nadie pidio en noviembre
-- Negocio: productos activos que no estan en ningun pedido no cancelado
-- hecho en noviembre, con las unidades que hay en todas las sedes.
-- Tecnica: NOT EXISTS (anti-join) + subconsulta escalar para sumar el
-- inventario de todas las sedes.
SELECT
    p.sku,
    p.name AS producto,
    p.category AS categoria,
    COALESCE((SELECT SUM(bs.quantity) FROM store.branch_stock bs WHERE bs.product_id = p.id), 0) AS unidades_inventario
FROM store.products p
WHERE p.is_active
  AND NOT EXISTS (
      SELECT 1
      FROM store.order_items oi
      JOIN store.orders o ON o.id = oi.order_id
      WHERE oi.product_id = p.id
        AND o.status <> 'CANCELADO'
        AND o.ordered_at >= '2026-11-01' AND o.ordered_at < '2026-12-01'
  )
ORDER BY p.sku;

-- Consulta 6 (bonificacion). Los que entrenan compran suplementos
-- Negocio: por socio con rutina y con compras de suplementos entregadas
-- (de cualquier fecha): objetivo de su rutina mas reciente, ultimo
-- suplemento recibido (entrega mas reciente; si hubo varios en esa entrega,
-- el de mayor valor en el renglon y, si empatan, el de menor SKU), fecha de
-- esa entrega y gasto total en suplementos.
-- Tecnica: CTEs + ROW_NUMBER() para escoger "la rutina mas reciente" y "el
-- ultimo suplemento" con desempates, y SUM() OVER para el gasto total.
WITH compras AS (
    SELECT o.member_id, o.delivered_at, p.sku, p.name,
           oi.quantity * oi.unit_price AS valor
    FROM store.order_items oi
    JOIN store.orders o ON o.id = oi.order_id
    JOIN store.products p ON p.id = oi.product_id
    WHERE o.status = 'ENTREGADO'
      AND p.category = 'SUPLEMENTO'
),
ultima_compra AS (
    SELECT c.*,
           ROW_NUMBER() OVER (
               PARTITION BY c.member_id
               ORDER BY c.delivered_at DESC, c.valor DESC, c.sku
           ) AS rn,
           SUM(c.valor) OVER (PARTITION BY c.member_id) AS total
    FROM compras c
),
rutina_reciente AS (
    SELECT r.member_id, r.goal,
           ROW_NUMBER() OVER (PARTITION BY r.member_id ORDER BY r.assigned_on DESC, r.id DESC) AS rn
    FROM training.routines r
)
SELECT
    m.document_number AS documento,
    m.first_name || ' ' || m.last_name AS socio,
    ru.goal AS objetivo,
    u.name AS ultimo_suplemento,
    u.delivered_at::DATE AS fecha_ultima_compra,
    ROUND(u.total, 2) AS total_suplementos
FROM commerce.members m
JOIN rutina_reciente ru ON ru.member_id = m.id AND ru.rn = 1
JOIN ultima_compra u ON u.member_id = m.id AND u.rn = 1
ORDER BY total_suplementos DESC, m.document_number;

-- ============================================================
-- 3. PL/pgSQL
-- ============================================================

-- 3.1 Funcion store.fn_stock_disponible
CREATE OR REPLACE FUNCTION store.fn_stock_disponible(p_branch_id BIGINT, p_product_id BIGINT)
RETURNS INT
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_stock INT;
    v_comprometido INT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM org.branches b WHERE b.id = p_branch_id)
       OR NOT EXISTS (SELECT 1 FROM store.products p WHERE p.id = p_product_id) THEN
        RETURN NULL;
    END IF;

    SELECT COALESCE(SUM(bs.quantity), 0)
    INTO v_stock
    FROM store.branch_stock bs
    WHERE bs.branch_id = p_branch_id
      AND bs.product_id = p_product_id;

    SELECT COALESCE(SUM(oi.quantity), 0)
    INTO v_comprometido
    FROM store.order_items oi
    JOIN store.orders o ON o.id = oi.order_id
    WHERE o.status = 'PENDIENTE'
      AND o.branch_id = p_branch_id
      AND oi.product_id = p_product_id;

    RETURN v_stock - v_comprometido;
END;
$$;

SELECT 'SUP-WHEY-1K en Cabecera' AS caso,
       store.fn_stock_disponible((SELECT id FROM org.branches WHERE name = 'Kinetika Cabecera'),
                                 (SELECT id FROM store.products WHERE sku = 'SUP-WHEY-1K')) AS disponible
UNION ALL
SELECT 'SUP-PRE-300 en Chapinero',
       store.fn_stock_disponible((SELECT id FROM org.branches WHERE name = 'Kinetika Chapinero'),
                                 (SELECT id FROM store.products WHERE sku = 'SUP-PRE-300'))
UNION ALL
SELECT 'ACC-SHAKER en Chapinero',
       store.fn_stock_disponible((SELECT id FROM org.branches WHERE name = 'Kinetika Chapinero'),
                                 (SELECT id FROM store.products WHERE sku = 'ACC-SHAKER'))
UNION ALL
SELECT 'SUP-WHEY-1K en Provenza (no maneja inventario)',
       store.fn_stock_disponible((SELECT id FROM org.branches WHERE name = 'Kinetika Provenza'),
                                 (SELECT id FROM store.products WHERE sku = 'SUP-WHEY-1K'))
UNION ALL
SELECT 'Sede que no existe (9999)',
       store.fn_stock_disponible(9999, (SELECT id FROM store.products WHERE sku = 'SUP-WHEY-1K'));
-- Resultado obtenido:
--                       caso                      | disponible
-- ------------------------------------------------+------------
--  SUP-WHEY-1K en Cabecera                        |         17
--  SUP-PRE-300 en Chapinero                       |         -1
--  ACC-SHAKER en Chapinero                        |         12
--  SUP-WHEY-1K en Provenza (no maneja inventario) |          0
--  Sede que no existe (9999)                      |       NULL
-- (SUP-WHEY-1K en Cabecera: 18 en inventario - 1 en el pedido pendiente KS-1055 = 17.
--  SUP-PRE-300 en Chapinero: 2 en inventario - 3 comprometidos en KS-1056 = -1.)

-- 3.2 Procedimiento store.sp_entregar_pedido
CREATE OR REPLACE PROCEDURE store.sp_entregar_pedido(p_order_number VARCHAR, p_delivered_at TIMESTAMP)
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_id BIGINT;
    v_status store.order_status;
    v_ordered_at TIMESTAMP;
    v_branch_id BIGINT;
    v_renglones INT;
    v_sku VARCHAR;
    v_hay INT;
    v_necesita INT;
BEGIN
    SELECT o.id, o.status, o.ordered_at, o.branch_id
    INTO v_order_id, v_status, v_ordered_at, v_branch_id
    FROM store.orders o
    WHERE o.order_number = p_order_number;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El pedido % no existe', p_order_number;
    END IF;
    IF v_status <> 'PENDIENTE' THEN
        RAISE EXCEPTION 'El pedido % no esta PENDIENTE (esta %)', p_order_number, v_status;
    END IF;
    IF p_delivered_at IS NULL THEN
        RAISE EXCEPTION 'La fecha de entrega del pedido % es obligatoria', p_order_number;
    END IF;
    IF p_delivered_at < v_ordered_at THEN
        RAISE EXCEPTION 'La fecha de entrega % es anterior a la fecha del pedido % (%)',
                        p_delivered_at, p_order_number, v_ordered_at;
    END IF;

    SELECT COUNT(*) INTO v_renglones
    FROM store.order_items oi
    WHERE oi.order_id = v_order_id;

    IF v_renglones = 0 THEN
        RAISE EXCEPTION 'El pedido % no tiene productos', p_order_number;
    END IF;

    SELECT p.sku, COALESCE(bs.quantity, 0), oi.quantity
    INTO v_sku, v_hay, v_necesita
    FROM store.order_items oi
    JOIN store.products p ON p.id = oi.product_id
    LEFT JOIN store.branch_stock bs
           ON bs.branch_id = v_branch_id AND bs.product_id = oi.product_id
    WHERE oi.order_id = v_order_id
      AND COALESCE(bs.quantity, 0) < oi.quantity
    ORDER BY p.sku
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'El producto % no alcanza para el pedido %: hay % y se necesitan %',
                        v_sku, p_order_number, v_hay, v_necesita;
    END IF;

    UPDATE store.branch_stock bs
    SET quantity = bs.quantity - oi.quantity
    FROM store.order_items oi
    WHERE oi.order_id = v_order_id
      AND bs.branch_id = v_branch_id
      AND bs.product_id = oi.product_id;

    INSERT INTO store.stock_movements (moved_at, movement_type, quantity, reason, branch_stock_id, order_id)
    SELECT p_delivered_at, 'VENTA', oi.quantity, 'Venta del pedido ' || p_order_number, bs.id, v_order_id
    FROM store.order_items oi
    JOIN store.branch_stock bs ON bs.branch_id = v_branch_id AND bs.product_id = oi.product_id
    WHERE oi.order_id = v_order_id;

    UPDATE store.orders
    SET status = 'ENTREGADO',
        delivered_at = p_delivered_at
    WHERE id = v_order_id;

    RAISE NOTICE 'Pedido % entregado el %', p_order_number, p_delivered_at;
END;
$$;

-- Prueba 1: KS-1055 a las 2026-11-30 10:00 (debe entregarse)
-- Antes
SELECT o.order_number, o.status, o.delivered_at FROM store.orders o WHERE o.order_number = 'KS-1055';
SELECT p.sku, bs.quantity AS inventario_cabecera
FROM store.branch_stock bs
JOIN store.products p ON p.id = bs.product_id
JOIN org.branches b ON b.id = bs.branch_id
WHERE b.name = 'Kinetika Cabecera' AND p.sku IN ('ACC-SHAKER', 'SUP-WHEY-1K')
ORDER BY p.sku;
SELECT COUNT(*) AS movimientos_antes FROM store.stock_movements;

CALL store.sp_entregar_pedido('KS-1055', TIMESTAMP '2026-11-30 10:00');

-- Despues
SELECT o.order_number, o.status, o.delivered_at FROM store.orders o WHERE o.order_number = 'KS-1055';
SELECT p.sku, bs.quantity AS inventario_cabecera
FROM store.branch_stock bs
JOIN store.products p ON p.id = bs.product_id
JOIN org.branches b ON b.id = bs.branch_id
WHERE b.name = 'Kinetika Cabecera' AND p.sku IN ('ACC-SHAKER', 'SUP-WHEY-1K')
ORDER BY p.sku;
SELECT sm.moved_at, sm.movement_type, sm.quantity, sm.reason, p.sku
FROM store.stock_movements sm
JOIN store.branch_stock bs ON bs.id = sm.branch_stock_id
JOIN store.products p ON p.id = bs.product_id
WHERE sm.order_id = (SELECT id FROM store.orders WHERE order_number = 'KS-1055')
ORDER BY p.sku;
-- Resultado obtenido (KS-1055 se entrego):
--   antes:   KS-1055 PENDIENTE sin fecha | ACC-SHAKER 15, SUP-WHEY-1K 18 | 57 movimientos en el kardex
--   despues: KS-1055 ENTREGADO 2026-11-30 10:00 | ACC-SHAKER 14, SUP-WHEY-1K 17
--            y 2 movimientos VENTA nuevos (uno por producto) con el pedido y la fecha de entrega

-- Pruebas que deben fallar
-- CALL store.sp_entregar_pedido('KS-9999', TIMESTAMP '2026-11-30 10:00');
-- ERROR:  El pedido KS-9999 no existe
-- CALL store.sp_entregar_pedido('KS-1001', TIMESTAMP '2026-11-30 10:00');
-- ERROR:  El pedido KS-1001 no esta PENDIENTE (esta ENTREGADO)
-- CALL store.sp_entregar_pedido('KS-1059', TIMESTAMP '2026-11-01 12:00');
-- ERROR:  La fecha de entrega 2026-11-01 12:00:00 es anterior a la fecha del pedido KS-1059 (2026-11-29 10:00:00)
-- CALL store.sp_entregar_pedido('KS-1056', TIMESTAMP '2026-11-30 10:00');
-- ERROR:  El producto SUP-PRE-300 no alcanza para el pedido KS-1056: hay 2 y se necesitan 3

SELECT p.sku, bs.quantity AS inventario_chapinero_antes
FROM store.branch_stock bs
JOIN store.products p ON p.id = bs.product_id
JOIN org.branches b ON b.id = bs.branch_id
WHERE b.name = 'Kinetika Chapinero' AND p.sku IN ('SUP-CREA-300', 'SUP-PRE-300')
ORDER BY p.sku;

DO $$
BEGIN
    CALL store.sp_entregar_pedido('KS-1056', TIMESTAMP '2026-11-30 10:00');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Rechazado: %', SQLERRM;
END;
$$;

SELECT p.sku, bs.quantity AS inventario_chapinero_despues
FROM store.branch_stock bs
JOIN store.products p ON p.id = bs.product_id
JOIN org.branches b ON b.id = bs.branch_id
WHERE b.name = 'Kinetika Chapinero' AND p.sku IN ('SUP-CREA-300', 'SUP-PRE-300')
ORDER BY p.sku;
SELECT o.order_number, o.status FROM store.orders o WHERE o.order_number = 'KS-1056';
-- Resultado obtenido: KS-1056 se rechaza y el inventario queda igual
--   antes:   SUP-CREA-300 = 5, SUP-PRE-300 = 2
--   NOTICE:  Rechazado: El producto SUP-PRE-300 no alcanza para el pedido KS-1056: hay 2 y se necesitan 3
--   despues: SUP-CREA-300 = 5, SUP-PRE-300 = 2  (SUP-CREA-300 no se desconto aunque si alcanzaba)
--   KS-1056 sigue PENDIENTE

-- 3.3 Trigger trg_order_items_before_insert (funcion store.fn_validar_renglon_pedido)
CREATE OR REPLACE FUNCTION store.fn_validar_renglon_pedido()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_number VARCHAR;
    v_status store.order_status;
    v_branch_id BIGINT;
    v_sku VARCHAR;
    v_price NUMERIC(12,2);
    v_active BOOLEAN;
    v_disponible INT;
BEGIN
    SELECT o.order_number, o.status, o.branch_id
    INTO v_order_number, v_status, v_branch_id
    FROM store.orders o
    WHERE o.id = NEW.order_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El pedido % no existe', NEW.order_id;
    END IF;
    IF v_status <> 'PENDIENTE' THEN
        RAISE EXCEPTION 'El pedido % no esta PENDIENTE (esta %): no se le pueden agregar productos',
                        v_order_number, v_status;
    END IF;

    SELECT p.sku, p.price, p.is_active
    INTO v_sku, v_price, v_active
    FROM store.products p
    WHERE p.id = NEW.product_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El producto % no existe', NEW.product_id;
    END IF;
    IF NOT v_active THEN
        RAISE EXCEPTION 'El producto % esta descontinuado y no se puede vender', v_sku;
    END IF;

    IF NEW.unit_price IS NULL THEN
        NEW.unit_price := v_price;
    END IF;

    v_disponible := store.fn_stock_disponible(v_branch_id, NEW.product_id);
    IF NEW.quantity > v_disponible THEN
        RAISE EXCEPTION 'No hay unidades suficientes de %: disponibles %, pedidas %',
                        v_sku, v_disponible, NEW.quantity;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_order_items_before_insert ON store.order_items;
CREATE TRIGGER trg_order_items_before_insert
BEFORE INSERT ON store.order_items
FOR EACH ROW
EXECUTE FUNCTION store.fn_validar_renglon_pedido();

-- Pedido de mostrador KS-CAJA-0001 (Cabecera, efectivo, sin app ni cupon)
INSERT INTO store.orders (order_number, ordered_at, payment_method, member_id, branch_id)
SELECT 'KS-CAJA-0001', TIMESTAMP '2026-11-30 09:00', 'EFECTIVO', m.id, b.id
FROM commerce.members m, org.branches b
WHERE m.document_number = '72928699'
  AND b.name = 'Kinetika Cabecera';

-- 1 SUP-CREA-300 sin precio (el trigger pone el de catalogo)
INSERT INTO store.order_items (quantity, order_id, product_id)
SELECT 1, o.id, p.id
FROM store.orders o, store.products p
WHERE o.order_number = 'KS-CAJA-0001' AND p.sku = 'SUP-CREA-300';

-- 2 BEB-ISO-600 a 6.900
INSERT INTO store.order_items (quantity, unit_price, order_id, product_id)
SELECT 2, 6900, o.id, p.id
FROM store.orders o, store.products p
WHERE o.order_number = 'KS-CAJA-0001' AND p.sku = 'BEB-ISO-600';

SELECT p.sku, oi.quantity, oi.unit_price AS precio_cobrado, p.price AS precio_catalogo
FROM store.order_items oi
JOIN store.orders o ON o.id = oi.order_id
JOIN store.products p ON p.id = oi.product_id
WHERE o.order_number = 'KS-CAJA-0001'
ORDER BY p.sku;
-- Resultado obtenido (el renglon sin precio quedo con el precio de catalogo):
--       sku      | quantity | precio_cobrado | precio_catalogo
-- --------------+----------+----------------+-----------------
--  BEB-ISO-600  |        2 |        6900.00 |         6900.00
--  SUP-CREA-300 |        1 |      119900.00 |       119900.00

-- Rechazos del trigger
-- INSERT INTO store.order_items (quantity, order_id, product_id) SELECT 1, o.id, p.id FROM store.orders o, store.products p WHERE o.order_number = 'KS-1001' AND p.sku = 'ACC-TOALLA';
-- ERROR:  El pedido KS-1001 no esta PENDIENTE (esta ENTREGADO): no se le pueden agregar productos
-- INSERT INTO store.order_items (quantity, order_id, product_id) SELECT 1, o.id, p.id FROM store.orders o, store.products p WHERE o.order_number = 'KS-1059' AND p.sku = 'ACC-CINTURON';
-- ERROR:  El producto ACC-CINTURON esta descontinuado y no se puede vender
-- INSERT INTO store.order_items (quantity, order_id, product_id) SELECT 5, o.id, p.id FROM store.orders o, store.products p WHERE o.order_number = 'KS-1059' AND p.sku = 'SUP-WHEY-2K';
-- ERROR:  No hay unidades suficientes de SUP-WHEY-2K: disponibles 3, pedidas 5
