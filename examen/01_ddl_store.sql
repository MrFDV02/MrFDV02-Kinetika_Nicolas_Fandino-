-- Kinetika Store - DDL del esquema store
DROP SCHEMA IF EXISTS store CASCADE;
CREATE SCHEMA store;

CREATE TYPE store.product_category AS ENUM ('SUPLEMENTO', 'BEBIDA', 'ACCESORIO', 'ROPA');
CREATE TYPE store.order_status AS ENUM ('PENDIENTE', 'ENTREGADO', 'CANCELADO');
CREATE TYPE store.movement_type AS ENUM ('INVENTARIO_INICIAL', 'REABASTECIMIENTO', 'VENTA');

-- RT-01, RT-12
CREATE TABLE store.products (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sku VARCHAR(30) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    category store.product_category NOT NULL,
    price NUMERIC(12,2) NOT NULL CHECK (price > 0),
    is_active BOOLEAN NOT NULL DEFAULT TRUE
);

-- RT-02, RT-12
CREATE TABLE store.branch_stock (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    quantity INT NOT NULL CHECK (quantity >= 0),
    branch_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    UNIQUE (branch_id, product_id),
    FOREIGN KEY (branch_id) REFERENCES org.branches(id),
    FOREIGN KEY (product_id) REFERENCES store.products(id)
);

-- RT-03, RT-04, RT-05, RT-06, RT-12
CREATE TABLE store.orders (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_number VARCHAR(20) NOT NULL UNIQUE,
    ordered_at TIMESTAMP NOT NULL,
    status store.order_status NOT NULL DEFAULT 'PENDIENTE',
    delivered_at TIMESTAMP,
    payment_method commerce.payment_method NOT NULL,
    payment_reference VARCHAR(40) UNIQUE,
    app_os VARCHAR(20),
    app_version VARCHAR(20),
    coupon_code VARCHAR(30),
    member_id BIGINT NOT NULL,
    branch_id BIGINT NOT NULL,
    CHECK ((status = 'ENTREGADO') = (delivered_at IS NOT NULL)),
    CHECK (delivered_at IS NULL OR delivered_at >= ordered_at),
    CHECK ((payment_method = 'EFECTIVO') = (payment_reference IS NULL)),
    FOREIGN KEY (member_id) REFERENCES commerce.members(id),
    FOREIGN KEY (branch_id) REFERENCES org.branches(id)
);

-- RT-07, RT-12
CREATE TABLE store.order_items (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_price NUMERIC(12,2) NOT NULL CHECK (unit_price > 0),
    order_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    UNIQUE (order_id, product_id),
    FOREIGN KEY (order_id) REFERENCES store.orders(id),
    FOREIGN KEY (product_id) REFERENCES store.products(id)
);

-- RT-08, RT-12
CREATE TABLE store.stock_movements (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    moved_at TIMESTAMP NOT NULL,
    movement_type store.movement_type NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    reason VARCHAR(100) NOT NULL,
    branch_stock_id BIGINT NOT NULL,
    order_id BIGINT,
    CHECK ((movement_type = 'VENTA') = (order_id IS NOT NULL)),
    FOREIGN KEY (branch_stock_id) REFERENCES store.branch_stock(id),
    FOREIGN KEY (order_id) REFERENCES store.orders(id)
);
