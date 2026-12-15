# Kinetika Store

## Qué problema resuelve

La tienda de las sedes de Kinetika (suplementos, bebidas, accesorios y ropa) vivía en una hoja de cálculo que nadie actualizaba a tiempo: se vendían productos sin existencias y no se sabía qué pedidos se podían entregar.
Este módulo lleva la tienda a la misma base `kinetika`, en un esquema propio `store`, con inventario por sede, kárdex de movimientos, pedidos con sus renglones, consultas para el negocio y entrega automatizada de pedidos.

## Orden de ejecución

Sobre la base `kinetika`, con el DDL de clase ya ejecutado, los archivos se ejecutan en este orden:

1. `01_ddl_store.sql`: elimina y crea el esquema `store`, sus 3 tipos y sus 5 tablas.
2. `02_dml_examen.sql`: carga las sedes, empleados, socios, rutinas y los datos de la tienda. Se entrega sin cambios y termina con una tabla de control de 8 filas en `OK`.
3. `03_examen_store.sql`: contiene las 3 secciones de la entrega:
   - 1. DML: cambios del 30 de noviembre.
   - 2. DQL: 5 consultas obligatorias y la consulta de bonificación.
   - 3. PL/pgSQL: función, procedimiento y trigger, con sus pruebas.

El orden importa: el `02` necesita las tablas del `01`, y el `03` necesita los datos del `02`. Los tres archivos deben ejecutarse de principio a fin sin errores.

## Diagrama E-R del esquema `store`

```mermaid
erDiagram
    PRODUCTS ||--o{ BRANCH_STOCK : "tiene inventario"
    PRODUCTS ||--o{ ORDER_ITEMS : "se vende en"
    ORDERS ||--|{ ORDER_ITEMS : "contiene"
    ORDERS ||--o{ STOCK_MOVEMENTS : "genera (VENTA)"
    BRANCH_STOCK ||--o{ STOCK_MOVEMENTS : "registra"
    ORG_BRANCHES ||--o{ BRANCH_STOCK : "inventario por sede"
    ORG_BRANCHES ||--o{ ORDERS : "sede de entrega"
    COMMERCE_MEMBERS ||--o{ ORDERS : "compra"

    PRODUCTS {
        bigint id PK
        varchar sku UK
        varchar name
        product_category category
        numeric price
        boolean is_active
    }
    BRANCH_STOCK {
        bigint id PK
        int quantity
        bigint branch_id FK
        bigint product_id FK
    }
    ORDERS {
        bigint id PK
        varchar order_number UK
        timestamp ordered_at
        order_status status
        timestamp delivered_at
        payment_method payment_method
        varchar payment_reference UK
        varchar app_os
        varchar app_version
        varchar coupon_code
        bigint member_id FK
        bigint branch_id FK
    }
    ORDER_ITEMS {
        bigint id PK
        int quantity
        numeric unit_price
        bigint order_id FK
        bigint product_id FK
    }
    STOCK_MOVEMENTS {
        bigint id PK
        timestamp moved_at
        movement_type movement_type
        int quantity
        varchar reason
        bigint branch_stock_id FK
        bigint order_id FK
    }
```

Las entidades `ORG_BRANCHES` y `COMMERCE_MEMBERS` pertenecen a los esquemas existentes de la base.

### Llaves foráneas hacia `org` y `commerce`

- `store.branch_stock.branch_id` → `org.branches(id)`.
- `store.orders.branch_id` → `org.branches(id)` (sede donde se recoge el pedido).
- `store.orders.member_id` → `commerce.members(id)`.

Además, `store.orders.payment_method` reutiliza el tipo `commerce.payment_method`; no es una llave foránea, es el mismo ENUM que usan las membresías.

## Por qué el precio cobrado va en el renglón del pedido

El precio de catálogo es una referencia que cambia con el tiempo; el precio cobrado es un hecho histórico. Si el total de un pedido se calculara siempre con `store.products.price`, un cambio de precio o un cupón alterarían pedidos que ya se vendieron y las ventas históricas dejarían de ser confiables.

Por eso `store.order_items.unit_price` guarda lo que realmente se cobró. El trigger solo usa el precio de catálogo cuando el renglón llega sin precio.

## Qué reglas protege la estructura y cuáles la lógica

| Regla | Quién la protege |
|---|---|
| RT-01: SKU único, categoría válida, precio mayor que 0 y marca de activo. | Estructura: `UNIQUE`, ENUM, `CHECK (price > 0)` e `is_active`. |
| RT-02: un renglón de inventario por producto y sede, con unidades mayores o iguales a 0. | Estructura: `UNIQUE (branch_id, product_id)` y `CHECK (quantity >= 0)`. |
| RT-03: número de pedido único, socio, sede, estado y método de pago. | Estructura: `UNIQUE`, llaves foráneas, ENUM `store.order_status` y tipo `commerce.payment_method`. |
| RT-04: fecha de entrega si y solo si está ENTREGADO, y no anterior al pedido. | Estructura: dos `CHECK`. |
| RT-05: efectivo sin referencia, los demás métodos con referencia, y referencia única. | Estructura: `CHECK ((payment_method = 'EFECTIVO') = (payment_reference IS NULL))` y `UNIQUE`. |
| RT-06: sistema, versión de la app y cupón opcionales. | Estructura: columnas sin `NOT NULL`. |
| RT-07: un producto no se repite en el pedido; cantidad y precio cobrado mayores que 0. | Estructura: `UNIQUE (order_id, product_id)` y `CHECK`. |
| RT-08: tipo de movimiento válido, unidades mayores que 0 y pedido si y solo si es VENTA. | Estructura: ENUM, `CHECK` y `CHECK ((movement_type = 'VENTA') = (order_id IS NOT NULL))`. |
| RT-09: solo se agregan productos a pedidos PENDIENTE, nunca descontinuados y nunca más de lo disponible. | Trigger `store.trg_order_items_before_insert`, que usa `store.fn_stock_disponible`. |
| RT-10: entregar un pedido es todo o nada. | Procedimiento `store.sp_entregar_pedido`. |
| RT-11: las ventas son los pedidos ENTREGADO; los cancelados no cuentan. | Consultas: filtran por `status`. |
| RT-12: el id lo pone la base de datos. | Estructura: `GENERATED ALWAYS AS IDENTITY`. |

La estructura protege las reglas que se pueden validar con los valores de una sola fila. La lógica (función, procedimiento y trigger) protege las que necesitan consultar otras tablas o ejecutar varias operaciones como una sola unidad.

## `fn_stock_disponible` es STABLE

`store.fn_stock_disponible` es `STABLE` porque solo lee tablas y, dentro de una misma consulta, devuelve el mismo resultado para los mismos argumentos.

No puede ser `IMMUTABLE` porque su resultado depende del inventario y de los pedidos pendientes, que cambian entre una consulta y otra; `IMMUTABLE` prometería un resultado fijo para siempre y PostgreSQL podría reutilizarlo con valores viejos. Tampoco es `VOLATILE` porque no modifica datos ni tiene efectos secundarios.

## Por qué el trigger es BEFORE y no AFTER

Porque las validaciones deben ocurrir antes de guardar el renglón: en un `BEFORE INSERT` basta con lanzar el error y el renglón nunca se inserta.

Además, el trigger modifica el renglón cuando llega sin precio y le pone el de catálogo. Ese cambio solo se guarda si se hace en un `BEFORE` devolviendo `NEW`; en un `AFTER` el renglón ya estaría insertado y los cambios a `NEW` se ignorarían. También se ejecuta antes de las validaciones de `NOT NULL` y de las llaves foráneas, por lo que puede completar `unit_price` antes de que la restricción lo revise.
