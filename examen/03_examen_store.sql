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
