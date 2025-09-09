-- =====================================================
-- SISTEMA DE GESTIÓN DE INVENTARIO - MySQL
-- Jorge Cárdenas
-- =====================================================

--0) Eliminar base de datos si existe
DROP DATABASE IF EXISTS inventory_db;

-- 1) Crear base de datos
CREATE DATABASE IF NOT EXISTS inventory_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE inventory_db;

-- =====================================================
-- 2) Crear tablas
-- =====================================================

-- Tabla productos
CREATE TABLE products (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(150) NOT NULL,
    descripcion TEXT,
    precio_unitario DECIMAL(12, 2) NOT NULL CHECK (precio_unitario > 0),
    cantidad_inventario INT NOT NULL DEFAULT 0 CHECK (cantidad_inventario >= 0),
    sku VARCHAR(50) UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE = InnoDB;

-- Tabla proveedores
CREATE TABLE providers (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(150) NOT NULL,
    direccion VARCHAR(250),
    telefono VARCHAR(30),
    email VARCHAR(150),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE = InnoDB;

-- Tabla intermedia producto-proveedor (m:n)
CREATE TABLE product_providers (
    id INT AUTO_INCREMENT PRIMARY KEY,
    product_id INT NOT NULL,
    provider_id INT NOT NULL,
    precio_proveedor DECIMAL(12, 2) CHECK (precio_proveedor >= 0),
    condicion TEXT,
    UNIQUE (product_id, provider_id),
    FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (provider_id) REFERENCES providers (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE = InnoDB;

-- Tabla transacciones
CREATE TABLE transactions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    tipo ENUM('compra', 'venta') NOT NULL,
    fecha DATE NOT NULL,
    cantidad INT NOT NULL CHECK (cantidad > 0),
    producto_id INT NOT NULL,
    proveedor_id INT NULL,
    precio_unitario_operacion DECIMAL(12, 2) NOT NULL CHECK (
        precio_unitario_operacion >= 0
    ),
    comentario TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (producto_id) REFERENCES products (id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (proveedor_id) REFERENCES providers (id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE = InnoDB;

-- =====================================================
-- 3) Triggers para gestión de inventario
-- =====================================================
DELIMITER $$

-- Trigger para evitar inventario negativo en ventas
CREATE TRIGGER trg_before_insert_transaction
BEFORE INSERT ON transactions
FOR EACH ROW
BEGIN
  DECLARE current_stock INT;
  
  IF NEW.tipo = 'venta' THEN
    SELECT cantidad_inventario INTO current_stock FROM products WHERE id = NEW.producto_id;
    IF current_stock IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Producto no existe';
    END IF;
    IF current_stock < NEW.cantidad THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Stock insuficiente para realizar la venta';
    END IF;
  END IF;
END$$

-- Trigger para actualizar automáticamente el inventario después de insertar transacciones
CREATE TRIGGER trg_after_insert_transaction
AFTER INSERT ON transactions
FOR EACH ROW
BEGIN
  IF NEW.tipo = 'compra' THEN
    UPDATE products 
    SET cantidad_inventario = cantidad_inventario + NEW.cantidad 
    WHERE id = NEW.producto_id;
  ELSEIF NEW.tipo = 'venta' THEN
    UPDATE products 
    SET cantidad_inventario = cantidad_inventario - NEW.cantidad 
    WHERE id = NEW.producto_id;
  END IF;
END$$

DELIMITER;

-- =====================================================
-- 4) Índices para mejorar rendimiento
-- =====================================================
CREATE INDEX idx_transactions_producto_fecha ON transactions (producto_id, fecha);

CREATE INDEX idx_products_sku ON products (sku);

-- =====================================================
-- 5) Inserción de datos de ejemplo
-- =====================================================
-- Proveedores
INSERT INTO
    providers (
        nombre,
        direccion,
        telefono,
        email
    )
VALUES (
        'Proveedora ABC',
        'Av. Principal 100',
        '+56 9 1234 5678',
        'contacto@abc.cl'
    ),
    (
        'Suministros Norte',
        'Calle Norte 25',
        '+56 9 9876 5432',
        'ventas@suministrosnorte.com'
    );

-- Productos
INSERT INTO
    products (
        nombre,
        descripcion,
        precio_unitario,
        cantidad_inventario,
        sku
    )
VALUES (
        'Cafetera Industrial',
        'Cafetera 10L/h',
        350000.00,
        5,
        'CAF-1000'
    ),
    (
        'Filtro Agua',
        'Filtro para purificación',
        12000.00,
        50,
        'FIL-200'
    ),
    (
        'Vaso Desechable 250ml',
        'Paquete 1000 unidades',
        8000.00,
        200,
        'VAS-250'
    );

-- Producto-Proveedor
INSERT INTO
    product_providers (
        product_id,
        provider_id,
        precio_proveedor,
        condicion
    )
VALUES (
        1,
        1,
        300000.00,
        'Entrega 7 días'
    ),
    (
        2,
        2,
        9000.00,
        'Entrega 3 días'
    ),
    (
        3,
        1,
        7000.00,
        'Entrega 5 días'
    );

-- Transacciones iniciales
INSERT INTO
    transactions (
        tipo,
        fecha,
        cantidad,
        producto_id,
        proveedor_id,
        precio_unitario_operacion,
        comentario
    )
VALUES (
        'compra',
        '2025-08-01',
        10,
        1,
        1,
        300000.00,
        'Compra inicial cafetera'
    ),
    (
        'compra',
        '2025-08-05',
        50,
        2,
        2,
        9000.00,
        'Reabastecimiento filtros'
    ),
    (
        'venta',
        '2025-08-10',
        20,
        3,
        NULL,
        8000.00,
        'Venta local'
    );

-- =====================================================
-- 6) Ejemplo de transacciones de venta y compra
-- =====================================================
-- Venta (el trigger actualizará automáticamente el inventario)
INSERT INTO
    transactions (
        tipo,
        fecha,
        cantidad,
        producto_id,
        proveedor_id,
        precio_unitario_operacion,
        comentario
    )
VALUES (
        'venta',
        CURDATE(),
        5,
        3,
        NULL,
        8000.00,
        'Venta mostrador - inventario actualizado automáticamente por trigger'
    );

-- Compra (el trigger actualizará automáticamente el inventario)
INSERT INTO
    transactions (
        tipo,
        fecha,
        cantidad,
        producto_id,
        proveedor_id,
        precio_unitario_operacion,
        comentario
    )
VALUES (
        'compra',
        CURDATE(),
        30,
        3,
        1,
        7000.00,
        'Compra por stock urgente - inventario actualizado automáticamente por trigger'
    );

-- =====================================================
-- 7) Consultas básicas de ejemplo
-- =====================================================
-- Todos los productos
SELECT
    id,
    nombre,
    descripcion,
    precio_unitario,
    cantidad_inventario,
    sku
FROM products
ORDER BY nombre;

-- Proveedores de un producto específico
SELECT p.id, p.nombre AS proveedor, pp.precio_proveedor, pp.condicion
FROM
    providers p
    JOIN product_providers pp ON p.id = pp.provider_id
WHERE
    pp.product_id = 2;

-- Transacciones de una fecha
SELECT
    t.id,
    t.tipo,
    t.fecha,
    t.cantidad,
    p.nombre AS producto,
    prov.nombre AS proveedor,
    t.precio_unitario_operacion
FROM
    transactions t
    JOIN products p ON t.producto_id = p.id
    LEFT JOIN providers prov ON t.proveedor_id = prov.id
WHERE
    t.fecha = '2025-08-10'
ORDER BY t.fecha;

-- Total productos vendidos/comprados
SELECT
    p.id,
    p.nombre,
    SUM(
        CASE
            WHEN t.tipo = 'venta' THEN t.cantidad
            ELSE 0
        END
    ) AS total_vendido,
    SUM(
        CASE
            WHEN t.tipo = 'compra' THEN t.cantidad
            ELSE 0
        END
    ) AS total_comprado
FROM products p
    LEFT JOIN transactions t ON t.producto_id = p.id
GROUP BY
    p.id,
    p.nombre;

-- Valor total de compras
SELECT SUM(
        t.cantidad * t.precio_unitario_operacion
    ) AS total_valor_compras
FROM transactions t
WHERE
    t.tipo = 'compra';

-- =====================================================
-- 8) Consultas complejas de ejemplo
-- =====================================================
-- Total de ventas por producto mes anterior
SELECT
    p.id,
    p.nombre,
    SUM(t.cantidad) AS total_unidades_vendidas,
    SUM(
        t.cantidad * t.precio_unitario_operacion
    ) AS total_ingresos
FROM transactions t
    JOIN products p ON t.producto_id = p.id
WHERE
    t.tipo = 'venta'
    AND t.fecha BETWEEN DATE_FORMAT(
        CURDATE() - INTERVAL 1 MONTH,
        '%Y-%m-01'
    ) AND LAST_DAY(CURDATE() - INTERVAL 1 MONTH)
GROUP BY
    p.id,
    p.nombre
ORDER BY total_unidades_vendidas DESC;

-- INNER JOIN: productos con transacciones
SELECT p.id, p.nombre, t.tipo, t.fecha, t.cantidad, t.precio_unitario_operacion
FROM products p
    INNER JOIN transactions t ON p.id = t.producto_id
ORDER BY t.fecha DESC;

-- LEFT JOIN: todos los productos y últimas transacciones
SELECT p.id, p.nombre, t.fecha, t.tipo, t.cantidad
FROM
    products p
    LEFT JOIN (
        SELECT producto_id, MAX(fecha) AS fecha
        FROM transactions
        GROUP BY
            producto_id
    ) mt ON p.id = mt.producto_id
    LEFT JOIN transactions t ON t.producto_id = p.id
    AND t.fecha = mt.fecha;

-- Productos no vendidos últimos 90 días
SELECT p.id, p.nombre, p.cantidad_inventario
FROM products p
WHERE
    NOT EXISTS (
        SELECT 1
        FROM transactions t
        WHERE
            t.producto_id = p.id
            AND t.tipo = 'venta'
            AND t.fecha >= DATE_SUB(CURDATE(), INTERVAL 90 DAY)
    );

-- Productos con proveedores (LEFT JOIN)
SELECT
    p.id AS product_id,
    p.nombre AS product_name,
    prov.id AS provider_id,
    prov.nombre AS provider_name,
    pp.precio_proveedor
FROM
    products p
    LEFT JOIN product_providers pp ON p.id = pp.product_id
    LEFT JOIN providers prov ON pp.provider_id = prov.id
ORDER BY p.nombre;

-- =====================================================
-- 9) Consultas de reporte
-- =====================================================
-- Stock bajo (<=10)
SELECT id, nombre, cantidad_inventario
FROM products
WHERE
    cantidad_inventario <= 10
ORDER BY cantidad_inventario ASC;

-- Top 10 productos vendidos últimos 30 días
SELECT p.id, p.nombre, SUM(t.cantidad) AS vendido_30d
FROM transactions t
    JOIN products p ON t.producto_id = p.id
WHERE
    t.tipo = 'venta'
    AND t.fecha >= DATE_SUB(CURDATE(), INTERVAL 30 DAY)
GROUP BY
    p.id,
    p.nombre
ORDER BY vendido_30d DESC
LIMIT 10;

-- Valor total inventario
SELECT SUM(
        cantidad_inventario * precio_unitario
    ) AS valor_total_inventario
FROM products;