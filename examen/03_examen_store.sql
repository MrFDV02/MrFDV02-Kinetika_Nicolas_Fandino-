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
