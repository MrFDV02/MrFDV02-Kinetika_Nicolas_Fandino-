-- =====================================================================
-- KINETIKA STORE - EXAMEN - DML COMPLETO (no lo modifiques)
-- PostgreSQL 18
--
-- Requisitos, en este orden:
--   1) tu base kinetika creada con el DDL de clase (esquemas org, commerce y training);
--   2) tu parte 1 del examen: esquema store, sus 3 tipos y sus 5 tablas.
--
-- Que trae:
--   A) lo que el examen usa de tu base: ciudades, sedes, empleados, socios y rutinas.
--      Si ya los tienes cargados, NO los duplica ni los cambia.
--   B) la tienda: productos, inventario por sede, pedidos, renglones y kardex.
--      Se puede ejecutar varias veces: primero vacia las 5 tablas de store.
--
-- Version para PEGAR en SQL Shell (psql): mismos datos que 02_dml_examen.sql,
-- pero sin tildes en el archivo. Las letras con tilde van como U&'\00F1' y
-- PostgreSQL las guarda bien. Conectate antes con:  \c kinetika
-- Al final hay una tabla de control: todas las filas deben decir OK.
-- =====================================================================
SET client_encoding = 'UTF8';

-- #####################################################################
-- A. DATOS BASE (org, commerce, training)
-- #####################################################################

INSERT INTO org.cities (name, department)
SELECT v.name, v.department
FROM (VALUES
    ('Bucaramanga', 'Santander'),
    ('Floridablanca', 'Santander'),
    (U&'Bogot\00E1', 'Cundinamarca'),
    (U&'Medell\00EDn', 'Antioquia'),
    (U&'Gir\00F3n', 'Santander')
) AS v (name, department)
WHERE NOT EXISTS (
    SELECT 1 FROM org.cities c WHERE c.name = v.name AND c.department = v.department
);

INSERT INTO org.branches (name, address, opened_on, max_capacity, status, city_id)
SELECT v.name, v.address, v.opened_on::DATE, v.max_capacity, v.status::org.branch_status, c.id
FROM (VALUES
    ('Kinetika Cabecera', 'Carrera 35 # 48-20', '2019-02-01', 180, 'ACTIVA', 'Bucaramanga'),
    (U&'Kinetika Ca\00F1averal', 'Calle 30 # 25-71', '2020-08-15', 150, 'ACTIVA', 'Floridablanca'),
    ('Kinetika Chapinero', 'Carrera 13 # 63-15', '2021-03-10', 200, 'ACTIVA', U&'Bogot\00E1'),
    ('Kinetika El Poblado', 'Carrera 43A # 9-50', '2022-06-01', 160, 'ACTIVA', U&'Medell\00EDn'),
    ('Kinetika Provenza', 'Calle 105 # 22-14', '2026-09-01', 120, 'EN_REMODELACION', 'Bucaramanga')
) AS v (name, address, opened_on, max_capacity, status, city)
JOIN org.cities c ON c.name = v.city
WHERE NOT EXISTS (SELECT 1 FROM org.branches b WHERE b.name = v.name)
ORDER BY v.opened_on;

INSERT INTO org.employees (document_number, full_name, email, role, hired_on, monthly_salary, is_active, branch_id)
SELECT v.document_number, v.full_name, v.email, v.role::org.employee_role, v.hired_on::DATE, v.monthly_salary, v.is_active, b.id
FROM (VALUES
    ('1098765432', U&'Laura M\00E9ndez', 'laura.mendez@kinetika.example.com', 'ENTRENADOR', '2019-02-01', 2800000, TRUE, 'Kinetika Cabecera'),
    ('1095123456', 'Camilo Rueda', 'camilo.rueda@kinetika.example.com', 'ENTRENADOR', '2020-01-15', 2600000, TRUE, 'Kinetika Cabecera'),
    ('1102345678', 'Paola Serrano', 'paola.serrano@kinetika.example.com', 'ENTRENADOR', '2020-08-15', 2700000, TRUE, U&'Kinetika Ca\00F1averal'),
    ('80456789', 'Diego Barrera', 'diego.barrera@kinetika.example.com', 'ENTRENADOR', '2021-03-10', 3000000, TRUE, 'Kinetika Chapinero'),
    ('52789012', 'Natalia Quintero', 'natalia.quintero@kinetika.example.com', 'ENTRENADOR', '2021-04-01', 2900000, TRUE, 'Kinetika Chapinero'),
    ('1037654321', 'Santiago Gil', 'santiago.gil@kinetika.example.com', 'ENTRENADOR', '2022-06-01', 2750000, TRUE, 'Kinetika El Poblado'),
    ('1098111222', 'Kevin Ardila', 'kevin.ardila@kinetika.example.com', 'ENTRENADOR', '2026-10-01', 2400000, TRUE, U&'Kinetika Ca\00F1averal'),
    ('63456789', 'Andrea Pinto', 'andrea.pinto@kinetika.example.com', 'ENTRENADOR', '2019-05-20', 2650000, FALSE, 'Kinetika Cabecera'),
    ('1098222333', 'Valeria Ortiz', 'valeria.ortiz@kinetika.example.com', 'RECEPCIONISTA', '2019-02-01', 1700000, TRUE, 'Kinetika Cabecera'),
    ('1100333444', U&'Juli\00E1n Prada', 'julian.prada@kinetika.example.com', 'RECEPCIONISTA', '2020-08-15', 1650000, TRUE, U&'Kinetika Ca\00F1averal'),
    ('1019444555', U&'M\00F3nica Castro', 'monica.castro@kinetika.example.com', 'RECEPCIONISTA', '2021-03-10', 1750000, TRUE, 'Kinetika Chapinero'),
    ('1036555666', 'Felipe Zuluaga', 'felipe.zuluaga@kinetika.example.com', 'RECEPCIONISTA', '2022-06-01', 1700000, TRUE, 'Kinetika El Poblado'),
    ('91234567', U&'Ricardo G\00F3mez', 'ricardo.gomez@kinetika.example.com', 'ADMINISTRADOR', '2019-01-10', 4500000, TRUE, 'Kinetika Cabecera'),
    ('43987654', 'Claudia Restrepo', 'claudia.restrepo@kinetika.example.com', 'ADMINISTRADOR', '2022-05-15', 4300000, TRUE, 'Kinetika El Poblado'),
    ('1098333444', U&'\00D3scar Delgado', 'oscar.delgado@kinetika.example.com', 'TECNICO', '2019-03-01', 2200000, TRUE, 'Kinetika Cabecera'),
    ('1020666777', U&'Hern\00E1n Bautista', 'hernan.bautista@kinetika.example.com', 'TECNICO', '2021-03-10', 2250000, TRUE, 'Kinetika Chapinero')
) AS v (document_number, full_name, email, role, hired_on, monthly_salary, is_active, branch)
JOIN org.branches b ON b.name = v.branch
WHERE NOT EXISTS (
    SELECT 1 FROM org.employees e WHERE e.document_number = v.document_number OR e.email = v.email
);

INSERT INTO commerce.members (document_number, first_name, last_name, email, phone, birth_date, joined_on, status, home_branch_id)
SELECT v.document_number, v.first_name, v.last_name, v.email, v.phone, v.birth_date::DATE, v.joined_on::DATE,
       v.status::commerce.member_status, b.id
FROM (VALUES
    ('72865305', 'Emilio', 'Ortega', 'emilio.ortega48@correo.example.com', '3057157128', '2002-07-05', '2024-01-13', 'ACTIVO', 'Kinetika Cabecera'),
    ('1099394183', U&'Tom\00E1s', 'Moreno', 'tomas.moreno14@correo.example.com', '3111744982', '1982-06-11', '2024-01-29', 'ACTIVO', 'Kinetika El Poblado'),
    ('1102997080', 'Felipe', 'Villamizar', 'felipe.villamizar45@correo.example.com', '3135560671', '1969-09-20', '2024-02-20', 'RETIRADO', 'Kinetika Cabecera'),
    ('1096542270', 'Santiago', U&'Su\00E1rez', 'santiago.suarez75@correo.example.com', '3137125955', '2004-08-18', '2024-03-01', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('1096524583', 'Samuel', U&'G\00F3mez', 'samuel.gomez68@correo.example.com', '3285055323', '1991-10-18', '2024-03-06', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('1100718639', 'Mateo', 'Mantilla', 'mateo.mantilla54@correo.example.com', '3115849289', '1969-10-07', '2024-03-22', 'CONGELADO', U&'Kinetika Ca\00F1averal'),
    ('75745198', 'Samuel', 'Moreno', NULL, '3036172885', '1966-08-21', '2024-04-22', 'ACTIVO', 'Kinetika Cabecera'),
    ('45720005', 'Sara', 'Uribe', 'sara.uribe80@correo.example.com', NULL, '1992-11-16', '2024-04-23', 'ACTIVO', 'Kinetika Cabecera'),
    ('1099115947', 'Valentina', 'Vargas', 'valentina.vargas57@correo.example.com', '3041628634', '1989-01-03', '2024-05-01', 'ACTIVO', 'Kinetika Cabecera'),
    ('64749105', 'Gabriela', U&'Rodr\00EDguez', 'gabriela.rodriguez46@correo.example.com', '3123978702', '1985-09-19', '2024-05-16', 'ACTIVO', 'Kinetika Cabecera'),
    ('41359098', 'Carlos', U&'Rodr\00EDguez', 'carlos.rodriguez9@correo.example.com', '3099136796', '1976-04-05', '2024-07-15', 'ACTIVO', 'Kinetika Cabecera'),
    ('71792151', U&'Jer\00F3nimo', 'Sierra', 'jeronimo.sierra1@correo.example.com', '3033252048', '1974-03-21', '2024-07-31', 'RETIRADO', 'Kinetika Cabecera'),
    ('1102395463', 'Alejandro', 'Sierra', 'alejandro.sierra39@correo.example.com', '3152699609', '1989-12-07', '2024-08-01', 'ACTIVO', 'Kinetika Cabecera'),
    ('1098661142', 'Valentina', U&'Pab\00F3n', 'valentina.pabon74@correo.example.com', '3243174461', '2002-07-30', '2024-08-10', 'ACTIVO', 'Kinetika Cabecera'),
    ('1098543552', U&'Andr\00E9s', 'Moreno', 'andres.moreno24@correo.example.com', '3102893458', '1966-02-11', '2024-08-27', 'ACTIVO', 'Kinetika Chapinero'),
    ('1096128111', 'Laura', 'Galvis', 'laura.galvis52@correo.example.com', '3216955381', '1970-12-08', '2024-10-06', 'ACTIVO', 'Kinetika Cabecera'),
    ('1096259920', 'Samuel', U&'Pab\00F3n', 'samuel.pabon17@correo.example.com', '3224477279', '1987-09-08', '2024-10-06', 'ACTIVO', 'Kinetika El Poblado'),
    ('62991235', U&'Luc\00EDa', 'Rojas', 'lucia.rojas13@correo.example.com', NULL, '1974-01-20', '2024-10-28', 'CONGELADO', U&'Kinetika Ca\00F1averal'),
    ('39909559', 'Santiago', 'Uribe', 'santiago.uribe29@correo.example.com', '3182904298', '1994-09-03', '2024-11-06', 'ACTIVO', 'Kinetika Cabecera'),
    ('77766930', 'Carlos', U&'G\00F3mez', NULL, '3286231191', '1980-08-15', '2024-11-20', 'ACTIVO', 'Kinetika Chapinero'),
    ('1097705964', 'Alejandro', 'Parra', 'alejandro.parra5@correo.example.com', '3189476935', '1979-02-08', '2024-12-13', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('70486352', U&'Nicol\00E1s', U&'Pe\00F1a', 'nicolas.pena15@correo.example.com', '3255597343', '1993-03-01', '2024-12-18', 'ACTIVO', 'Kinetika El Poblado'),
    ('59340160', 'Mateo', 'Uribe', 'mateo.uribe30@correo.example.com', '3156473684', '1985-06-09', '2024-12-21', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('1099822792', 'Santiago', 'Vargas', 'santiago.vargas47@correo.example.com', '3285849744', '1988-11-11', '2024-12-29', 'RETIRADO', 'Kinetika Chapinero'),
    ('1100087377', 'Manuela', U&'Mart\00EDnez', 'manuela.martinez65@correo.example.com', '3132347416', '1967-05-06', '2025-01-02', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('37772769', 'Luisa', 'Duarte', 'luisa.duarte55@correo.example.com', '3076224458', '1969-08-25', '2025-01-10', 'ACTIVO', 'Kinetika El Poblado'),
    ('1101337557', 'Daniela', U&'G\00F3mez', 'daniela.gomez32@correo.example.com', '3265222649', '1966-04-05', '2025-01-14', 'ACTIVO', 'Kinetika Cabecera'),
    ('1095634632', U&'Nicol\00E1s', U&'G\00F3mez', 'nicolas.gomez67@correo.example.com', NULL, '1987-05-23', '2025-01-18', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('45092853', U&'Sebasti\00E1n', 'Castillo', 'sebastian.castillo58@correo.example.com', '3117838397', '1984-01-31', '2025-01-22', 'ACTIVO', 'Kinetika El Poblado'),
    ('1096297491', 'Natalia', U&'Rinc\00F3n', 'natalia.rincon22@correo.example.com', '3299108767', '1983-11-26', '2025-01-26', 'CONGELADO', 'Kinetika Chapinero'),
    ('1101025421', 'Emilio', U&'G\00F3mez', 'emilio.gomez70@correo.example.com', '3164559013', '2000-10-31', '2025-02-06', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('1096841603', 'Mateo', 'Duarte', 'mateo.duarte50@correo.example.com', '3209649011', '2005-08-15', '2025-02-18', 'ACTIVO', 'Kinetika El Poblado'),
    ('68691062', U&'Sebasti\00E1n', U&'C\00E1rdenas', NULL, '3177025116', '1999-08-16', '2025-03-07', 'ACTIVO', 'Kinetika Chapinero'),
    ('86750169', 'Paula', 'Castillo', 'paula.castillo51@correo.example.com', '3101934243', '1979-03-03', '2025-03-22', 'ACTIVO', 'Kinetika Chapinero'),
    ('41962670', 'Camila', U&'Ram\00EDrez', 'camila.ramirez59@correo.example.com', '3207193045', '1996-08-13', '2025-03-27', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('58606173', 'Paula', 'Moreno', 'paula.moreno36@correo.example.com', '3088770980', '1969-02-13', '2025-06-12', 'RETIRADO', U&'Kinetika Ca\00F1averal'),
    ('1096807386', U&'Nicol\00E1s', 'Navas', 'nicolas.navas62@correo.example.com', '3016291765', '1976-11-09', '2025-06-21', 'ACTIVO', 'Kinetika Chapinero'),
    ('1102208047', U&'Mart\00EDn', 'Moreno', 'martin.moreno16@correo.example.com', NULL, '1984-03-13', '2025-06-28', 'ACTIVO', 'Kinetika El Poblado'),
    ('45715822', U&'Andr\00E9s', 'Jaimes', 'andres.jaimes25@correo.example.com', '3212165539', '1980-01-17', '2025-07-24', 'ACTIVO', 'Kinetika Cabecera'),
    ('72904578', 'Isabella', U&'C\00E1rdenas', 'isabella.cardenas63@correo.example.com', '3129545775', '1986-08-17', '2025-08-04', 'ACTIVO', 'Kinetika Chapinero'),
    ('78964348', U&'Andr\00E9s', 'Moreno', 'andres.moreno26@correo.example.com', '3177731540', '2005-11-06', '2025-08-18', 'ACTIVO', 'Kinetika Chapinero'),
    ('1101628146', U&'Nicol\00E1s', U&'C\00E1rdenas', 'nicolas.cardenas41@correo.example.com', '3285194228', '2004-01-18', '2025-08-30', 'CONGELADO', 'Kinetika El Poblado'),
    ('50462873', 'Manuela', U&'Ram\00EDrez', 'manuela.ramirez43@correo.example.com', '3109004846', '1995-12-11', '2025-09-10', 'ACTIVO', 'Kinetika Chapinero'),
    ('1101795919', 'Paula', U&'Pab\00F3n', 'paula.pabon11@correo.example.com', '3087718936', '1967-06-08', '2025-09-15', 'ACTIVO', 'Kinetika Chapinero'),
    ('72928699', 'Paula', 'Villamizar', 'paula.villamizar12@correo.example.com', '3126351551', '1966-10-04', '2025-10-21', 'ACTIVO', 'Kinetika Cabecera'),
    ('1097842542', U&'Nicol\00E1s', 'Rojas', NULL, '3031291440', '1968-01-10', '2025-11-25', 'ACTIVO', 'Kinetika Cabecera'),
    ('42473210', 'Paula', 'Moreno', 'paula.moreno4@correo.example.com', '3267456670', '1985-01-21', '2025-11-26', 'ACTIVO', 'Kinetika Chapinero'),
    ('1096110024', 'Carlos', U&'Ram\00EDrez', 'carlos.ramirez8@correo.example.com', NULL, '1975-05-13', '2025-11-29', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('66038288', 'Emilio', 'Duarte', 'emilio.duarte3@correo.example.com', '3159092873', '1986-06-06', '2025-12-09', 'ACTIVO', 'Kinetika Chapinero'),
    ('1095557512', 'Gabriela', U&'G\00F3mez', 'gabriela.gomez66@correo.example.com', '3024423969', '2003-12-06', '2025-12-16', 'ACTIVO', 'Kinetika Chapinero'),
    ('1095053022', U&'Nicol\00E1s', 'Mantilla', 'nicolas.mantilla34@correo.example.com', '3068558597', '1987-05-13', '2025-12-17', 'ACTIVO', 'Kinetika Chapinero'),
    ('1101833501', 'Mateo', U&'Rodr\00EDguez', 'mateo.rodriguez21@correo.example.com', '3045840865', '1977-07-20', '2025-12-19', 'ACTIVO', 'Kinetika El Poblado'),
    ('81373273', 'Luisa', 'Mantilla', 'luisa.mantilla27@correo.example.com', '3116339369', '1997-12-30', '2025-12-19', 'ACTIVO', 'Kinetika El Poblado'),
    ('65918584', U&'Nicol\00E1s', 'Duarte', 'nicolas.duarte10@correo.example.com', '3249307291', '2004-10-23', '2025-12-29', 'CONGELADO', 'Kinetika Cabecera'),
    ('91780208', U&'Sebasti\00E1n', U&'Pab\00F3n', 'sebastian.pabon49@correo.example.com', '3248139349', '1982-06-11', '2026-01-15', 'ACTIVO', 'Kinetika Chapinero'),
    ('64749373', U&'Mart\00EDn', 'Castillo', 'martin.castillo79@correo.example.com', '3024244995', '1999-04-15', '2026-01-24', 'ACTIVO', 'Kinetika El Poblado'),
    ('57992774', 'Laura', 'Moreno', 'laura.moreno37@correo.example.com', '3131875523', '1976-05-24', '2026-01-26', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('1095618372', 'Felipe', U&'Ram\00EDrez', 'felipe.ramirez73@correo.example.com', NULL, '1999-10-03', '2026-02-22', 'ACTIVO', 'Kinetika Cabecera'),
    ('1100430825', 'Samuel', U&'G\00F3mez', NULL, '3281743233', '1975-04-23', '2026-03-06', 'ACTIVO', 'Kinetika Cabecera'),
    ('1099978871', 'Laura', 'Moreno', 'laura.moreno40@correo.example.com', '3205207693', '1990-10-16', '2026-03-18', 'ACTIVO', 'Kinetika Chapinero'),
    ('87203806', 'Natalia', U&'Su\00E1rez', 'natalia.suarez72@correo.example.com', '3199280495', '2003-04-16', '2026-03-24', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('54965685', 'Mariana', U&'G\00F3mez', 'mariana.gomez61@correo.example.com', '3244933348', '1977-06-01', '2026-04-02', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('47647893', 'Luisa', U&'Mart\00EDnez', 'luisa.martinez18@correo.example.com', '3234732577', '1979-01-23', '2026-04-06', 'ACTIVO', 'Kinetika Cabecera'),
    ('1098540563', U&'Andr\00E9s', U&'Mart\00EDnez', 'andres.martinez31@correo.example.com', '3135683483', '1972-11-21', '2026-04-10', 'ACTIVO', 'Kinetika Chapinero'),
    ('47688640', 'Alejandro', 'Duarte', 'alejandro.duarte76@correo.example.com', '3144026755', '2006-08-07', '2026-04-13', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('1095854514', U&'Andr\00E9s', 'Moreno', 'andres.moreno33@correo.example.com', '3095380394', '1991-07-05', '2026-04-17', 'ACTIVO', 'Kinetika El Poblado'),
    ('1101516347', 'David', 'Vargas', 'david.vargas28@correo.example.com', '3237356101', '1968-11-06', '2026-04-30', 'CONGELADO', 'Kinetika Chapinero'),
    ('1100880746', 'Natalia', 'Duarte', 'natalia.duarte42@correo.example.com', NULL, '1998-09-06', '2026-05-07', 'ACTIVO', 'Kinetika Cabecera'),
    ('61760709', 'Laura', U&'Rodr\00EDguez', 'laura.rodriguez44@correo.example.com', '3041763704', '1997-10-19', '2026-05-14', 'ACTIVO', 'Kinetika Cabecera'),
    ('83793569', 'Antonia', 'Rojas', 'antonia.rojas60@correo.example.com', '3139065668', '1972-11-16', '2026-06-21', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('53288108', U&'Andr\00E9s', 'Duarte', 'andres.duarte2@correo.example.com', '3045039910', '1978-03-29', '2026-06-26', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('37190664', U&'Mart\00EDn', U&'C\00E1rdenas', NULL, '3102278708', '1972-08-25', '2026-07-09', 'ACTIVO', 'Kinetika Cabecera'),
    ('78630002', 'Sara', 'Navas', 'sara.navas35@correo.example.com', '3181181301', '1977-09-06', '2026-07-10', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('1101184245', U&'Jer\00F3nimo', U&'Rodr\00EDguez', 'jeronimo.rodriguez38@correo.example.com', '3164196841', '1975-10-03', '2026-07-19', 'ACTIVO', 'Kinetika Chapinero'),
    ('1097251889', 'Laura', 'Villamizar', 'laura.villamizar19@correo.example.com', '3023240332', '1997-11-17', '2026-07-21', 'ACTIVO', 'Kinetika El Poblado'),
    ('43112485', U&'Mart\00EDn', 'Jaimes', 'martin.jaimes6@correo.example.com', '3054339329', '1989-10-30', '2026-08-03', 'ACTIVO', 'Kinetika Chapinero'),
    ('41368504', 'Juliana', U&'Mart\00EDnez', 'juliana.martinez69@correo.example.com', '3229666491', '1994-04-02', '2026-08-25', 'ACTIVO', 'Kinetika Cabecera'),
    ('1102560233', 'Sara', 'Sierra', 'sara.sierra56@correo.example.com', NULL, '1976-12-17', '2026-09-14', 'ACTIVO', 'Kinetika Cabecera'),
    ('1095262524', 'Antonia', 'Sierra', 'antonia.sierra77@correo.example.com', '3003215122', '1977-04-01', '2026-09-17', 'ACTIVO', U&'Kinetika Ca\00F1averal'),
    ('1096069695', 'Alejandro', U&'Pe\00F1a', 'alejandro.pena20@correo.example.com', '3122504380', '1986-10-17', '2026-09-25', 'ACTIVO', 'Kinetika Chapinero')
) AS v (document_number, first_name, last_name, email, phone, birth_date, joined_on, status, branch)
JOIN org.branches b ON b.name = v.branch
WHERE NOT EXISTS (
    SELECT 1 FROM commerce.members m WHERE m.document_number = v.document_number OR m.email = v.email
);

-- Quien refirio a quien (solo si todavia no esta registrado)
UPDATE commerce.members m
SET referred_by_id = r.id
FROM (VALUES
    ('1099115947', '75745198'),
    ('1098543552', '1099115947'),
    ('1097705964', '1098543552'),
    ('1095634632', '62991235'),
    ('86750169', '1096841603'),
    ('72904578', '58606173'),
    ('72928699', '1101628146'),
    ('1095053022', '66038288'),
    ('1095618372', '81373273'),
    ('54965685', '91780208'),
    ('61760709', '1100430825'),
    ('78630002', '53288108'),
    ('43112485', '1101516347'),
    ('1095262524', '41368504')
) AS v (document_number, referred_by)
JOIN commerce.members r ON r.document_number = v.referred_by
WHERE m.document_number = v.document_number
  AND m.referred_by_id IS NULL;

INSERT INTO training.routines (assigned_on, goal, notes, member_id, trainer_id)
SELECT v.assigned_on::DATE, v.goal::training.goal_type, v.notes, m.id, e.id
FROM (VALUES
    ('72865305', '1098765432', '2026-07-06', 'MOVILIDAD', NULL),
    ('1096524583', '1102345678', '2026-06-14', 'PERDER_PESO', U&'Retoma despu\00E9s de 6 meses'),
    ('75745198', '1098765432', '2026-06-03', 'GANAR_MASA', U&'Prefiere entrenar en la ma\00F1ana'),
    ('1099115947', '1098765432', '2026-06-01', 'MOVILIDAD', U&'Retoma despu\00E9s de 6 meses'),
    ('41359098', '1098765432', '2026-07-06', 'PERDER_PESO', NULL),
    ('1102395463', '1098765432', '2026-06-29', 'RESISTENCIA', NULL),
    ('1098543552', '80456789', '2026-06-02', 'MOVILIDAD', NULL),
    ('1096259920', '1037654321', '2026-06-24', 'GANAR_MASA', NULL),
    ('39909559', '1098765432', '2026-06-01', 'RESISTENCIA', NULL),
    ('1097705964', '1098111222', '2026-07-03', 'MOVILIDAD', U&'Prefiere entrenar en la ma\00F1ana'),
    ('59340160', '1102345678', '2026-07-09', 'MOVILIDAD', U&'Prefiere entrenar en la ma\00F1ana'),
    ('1100087377', '1102345678', '2026-06-12', 'PERDER_PESO', 'Rodilla izquierda sensible'),
    ('1101337557', '1095123456', '2026-07-04', 'GANAR_MASA', U&'Retoma despu\00E9s de 6 meses'),
    ('45092853', '1037654321', '2026-07-08', 'MOVILIDAD', U&'Preparaci\00F3n para media marat\00F3n'),
    ('1101025421', '1102345678', '2026-07-08', 'PERDER_PESO', U&'Controlar frecuencia card\00EDaca'),
    ('68691062', '52789012', '2026-06-07', 'PERDER_PESO', U&'Preparaci\00F3n para media marat\00F3n'),
    ('41962670', '1102345678', '2026-06-02', 'RESISTENCIA', 'Rodilla izquierda sensible'),
    ('1096807386', '52789012', '2026-07-11', 'RESISTENCIA', U&'Retoma despu\00E9s de 6 meses'),
    ('45715822', '1095123456', '2026-07-07', 'GANAR_MASA', NULL),
    ('78964348', '52789012', '2026-06-07', 'PERDER_PESO', U&'Prefiere entrenar en la ma\00F1ana'),
    ('50462873', '80456789', '2026-06-20', 'RESISTENCIA', U&'Prefiere entrenar en la ma\00F1ana'),
    ('72928699', '1098765432', '2026-06-09', 'RESISTENCIA', U&'Controlar frecuencia card\00EDaca'),
    ('42473210', '80456789', '2026-06-23', 'GANAR_MASA', U&'Preparaci\00F3n para media marat\00F3n'),
    ('66038288', '80456789', '2026-06-07', 'MOVILIDAD', NULL),
    ('1095053022', '80456789', '2026-06-06', 'PERDER_PESO', 'Rodilla izquierda sensible'),
    ('81373273', '1037654321', '2026-06-23', 'PERDER_PESO', 'Rodilla izquierda sensible'),
    ('91780208', '80456789', '2026-06-05', 'MOVILIDAD', 'Rodilla izquierda sensible'),
    ('57992774', '1102345678', '2026-06-02', 'MOVILIDAD', U&'Controlar frecuencia card\00EDaca'),
    ('1100430825', '1098765432', '2026-06-03', 'RESISTENCIA', NULL),
    ('87203806', '1098111222', '2026-06-01', 'PERDER_PESO', 'Rodilla izquierda sensible'),
    ('47647893', '1095123456', '2026-06-08', 'RESISTENCIA', NULL),
    ('47688640', '1098111222', '2026-06-06', 'RESISTENCIA', U&'Controlar frecuencia card\00EDaca'),
    ('61760709', '1098765432', '2026-07-08', 'MOVILIDAD', 'Rodilla izquierda sensible'),
    ('53288108', '1102345678', '2026-06-26', 'RESISTENCIA', NULL),
    ('78630002', '1098111222', '2026-08-17', 'GANAR_MASA', U&'Prefiere entrenar en la ma\00F1ana'),
    ('1097251889', '1037654321', '2026-07-24', 'PERDER_PESO', U&'Preparaci\00F3n para media marat\00F3n'),
    ('41368504', '1098765432', '2026-10-02', 'RESISTENCIA', U&'Controlar frecuencia card\00EDaca'),
    ('1095262524', '1098111222', '2026-09-28', 'GANAR_MASA', 'Rodilla izquierda sensible')
) AS v (member_document, trainer_document, assigned_on, goal, notes)
JOIN commerce.members m ON m.document_number = v.member_document
JOIN org.employees e ON e.document_number = v.trainer_document
WHERE NOT EXISTS (
    SELECT 1 FROM training.routines r WHERE r.member_id = m.id AND r.assigned_on = v.assigned_on::DATE
);

-- #####################################################################
-- B. LA TIENDA (store)
-- #####################################################################

-- Si vuelves a ejecutar este archivo, la tienda empieza de cero.
TRUNCATE store.stock_movements, store.order_items, store.orders, store.branch_stock, store.products RESTART IDENTITY;

-- Si ya creaste el trigger de la parte 4, se apaga mientras entran los datos historicos.
ALTER TABLE store.order_items DISABLE TRIGGER USER;

INSERT INTO store.products (sku, name, category, price, is_active) VALUES
    ('SUP-WHEY-1K', U&'Prote\00EDna whey 1 kg', 'SUPLEMENTO', 189900, TRUE),
    ('SUP-WHEY-2K', U&'Prote\00EDna whey 2 kg', 'SUPLEMENTO', 339900, TRUE),
    ('SUP-CREA-300', 'Creatina monohidratada 300 g', 'SUPLEMENTO', 119900, TRUE),
    ('SUP-BCAA-250', U&'Amino\00E1cidos BCAA 250 g', 'SUPLEMENTO', 89900, TRUE),
    ('SUP-PRE-300', 'Pre-entreno 300 g', 'SUPLEMENTO', 109900, TRUE),
    ('SUP-COLA-300', U&'Col\00E1geno hidrolizado 300 g', 'SUPLEMENTO', 79900, TRUE),
    ('BEB-ISO-600', U&'Bebida isot\00F3nica 600 ml', 'BEBIDA', 6900, TRUE),
    ('BEB-AGUA-1L', 'Agua sin gas 1 L', 'BEBIDA', 4500, TRUE),
    ('BEB-PROT-330', U&'Batido de prote\00EDna listo 330 ml', 'BEBIDA', 12900, TRUE),
    ('ACC-SHAKER', 'Shaker Kinetika 700 ml', 'ACCESORIO', 24900, TRUE),
    ('ACC-GUANTES', 'Guantes de entrenamiento', 'ACCESORIO', 59900, TRUE),
    ('ACC-BANDAS', U&'Set de bandas el\00E1sticas', 'ACCESORIO', 69900, TRUE),
    ('ACC-TOALLA', 'Toalla de microfibra', 'ACCESORIO', 34900, TRUE),
    ('ACC-CINTURON', U&'Cintur\00F3n de levantamiento', 'ACCESORIO', 129900, FALSE),
    ('ROP-CAMI-DRY', 'Camiseta Kinetika dry-fit', 'ROPA', 64900, TRUE),
    ('ROP-LEGG', 'Leggings Kinetika', 'ROPA', 89900, TRUE);

-- Conteo fisico del 30 de noviembre a las 6:00 a. m.
INSERT INTO store.branch_stock (quantity, branch_id, product_id)
SELECT v.quantity, b.id, p.id
FROM (VALUES
    ('Kinetika Cabecera', 'SUP-WHEY-1K', 8),
    (U&'Kinetika Ca\00F1averal', 'SUP-WHEY-1K', 5),
    ('Kinetika Chapinero', 'SUP-WHEY-1K', 7),
    ('Kinetika El Poblado', 'SUP-WHEY-1K', 4),
    ('Kinetika Cabecera', 'SUP-WHEY-2K', 3),
    ('Kinetika Chapinero', 'SUP-WHEY-2K', 4),
    ('Kinetika El Poblado', 'SUP-WHEY-2K', 2),
    ('Kinetika Cabecera', 'SUP-CREA-300', 6),
    (U&'Kinetika Ca\00F1averal', 'SUP-CREA-300', 4),
    ('Kinetika Chapinero', 'SUP-CREA-300', 5),
    ('Kinetika El Poblado', 'SUP-CREA-300', 3),
    ('Kinetika Cabecera', 'SUP-BCAA-250', 5),
    (U&'Kinetika Ca\00F1averal', 'SUP-BCAA-250', 3),
    ('Kinetika Chapinero', 'SUP-BCAA-250', 4),
    ('Kinetika El Poblado', 'SUP-BCAA-250', 2),
    ('Kinetika Cabecera', 'SUP-PRE-300', 4),
    ('Kinetika Chapinero', 'SUP-PRE-300', 2),
    ('Kinetika El Poblado', 'SUP-PRE-300', 3),
    ('Kinetika Cabecera', 'SUP-COLA-300', 4),
    (U&'Kinetika Ca\00F1averal', 'SUP-COLA-300', 2),
    ('Kinetika Chapinero', 'SUP-COLA-300', 3),
    ('Kinetika Cabecera', 'BEB-ISO-600', 48),
    (U&'Kinetika Ca\00F1averal', 'BEB-ISO-600', 36),
    ('Kinetika Chapinero', 'BEB-ISO-600', 40),
    ('Kinetika El Poblado', 'BEB-ISO-600', 30),
    ('Kinetika Cabecera', 'BEB-AGUA-1L', 60),
    (U&'Kinetika Ca\00F1averal', 'BEB-AGUA-1L', 45),
    ('Kinetika Chapinero', 'BEB-AGUA-1L', 50),
    ('Kinetika El Poblado', 'BEB-AGUA-1L', 40),
    ('Kinetika Cabecera', 'BEB-PROT-330', 24),
    (U&'Kinetika Ca\00F1averal', 'BEB-PROT-330', 12),
    ('Kinetika Chapinero', 'BEB-PROT-330', 18),
    ('Kinetika El Poblado', 'BEB-PROT-330', 12),
    ('Kinetika Cabecera', 'ACC-SHAKER', 15),
    (U&'Kinetika Ca\00F1averal', 'ACC-SHAKER', 10),
    ('Kinetika Chapinero', 'ACC-SHAKER', 12),
    ('Kinetika El Poblado', 'ACC-SHAKER', 8),
    ('Kinetika Cabecera', 'ACC-GUANTES', 6),
    (U&'Kinetika Ca\00F1averal', 'ACC-GUANTES', 2),
    ('Kinetika Chapinero', 'ACC-GUANTES', 5),
    ('Kinetika El Poblado', 'ACC-GUANTES', 4),
    ('Kinetika Cabecera', 'ACC-BANDAS', 5),
    (U&'Kinetika Ca\00F1averal', 'ACC-BANDAS', 4),
    ('Kinetika Chapinero', 'ACC-BANDAS', 6),
    ('Kinetika Cabecera', 'ACC-TOALLA', 10),
    ('Kinetika Chapinero', 'ACC-TOALLA', 8),
    ('Kinetika El Poblado', 'ACC-TOALLA', 6),
    ('Kinetika Cabecera', 'ACC-CINTURON', 3),
    ('Kinetika Chapinero', 'ACC-CINTURON', 0),
    ('Kinetika Cabecera', 'ROP-CAMI-DRY', 12),
    (U&'Kinetika Ca\00F1averal', 'ROP-CAMI-DRY', 8),
    ('Kinetika Chapinero', 'ROP-CAMI-DRY', 10),
    ('Kinetika Cabecera', 'ROP-LEGG', 6),
    (U&'Kinetika Ca\00F1averal', 'ROP-LEGG', 0),
    ('Kinetika Chapinero', 'ROP-LEGG', 5)
) AS v (branch, sku, quantity)
JOIN org.branches b ON b.name = v.branch
JOIN store.products p ON p.sku = v.sku
ORDER BY b.id, p.id;

INSERT INTO store.orders (order_number, ordered_at, status, delivered_at, payment_method, payment_reference,
                          app_os, app_version, coupon_code, member_id, branch_id)
SELECT v.order_number, v.ordered_at::TIMESTAMP, v.status::store.order_status, v.delivered_at::TIMESTAMP,
       v.payment_method::commerce.payment_method, v.payment_reference, v.app_os, v.app_version, v.coupon_code, m.id, b.id
FROM (VALUES
    ('KS-1001', '2026-10-03 19:00', 'ENTREGADO', '2026-10-04 07:30', 'TARJETA', 'TRX-771007', 'web', NULL, NULL, '1101025421', U&'Kinetika Ca\00F1averal'),
    ('KS-1002', '2026-10-04 18:30', 'ENTREGADO', '2026-10-05 07:00', 'PSE', 'PSE-771014', 'web', NULL, NULL, '1095618372', 'Kinetika Cabecera'),
    ('KS-1003', '2026-10-05 15:15', 'ENTREGADO', '2026-10-06 07:00', 'PSE', 'PSE-771021', 'android', '3.3.2', NULL, '1099115947', 'Kinetika Cabecera'),
    ('KS-1004', '2026-10-06 13:15', 'ENTREGADO', '2026-10-07 14:15', 'TRANSFERENCIA', 'TRX-771028', 'android', '3.4.0', NULL, '47647893', 'Kinetika Cabecera'),
    ('KS-1005', '2026-10-07 10:15', 'ENTREGADO', '2026-10-07 16:15', 'TARJETA', 'TRX-771035', 'ios', '3.4.0', 'KINETIKA10', '45092853', 'Kinetika El Poblado'),
    ('KS-1006', '2026-10-08 12:45', 'ENTREGADO', '2026-10-09 07:00', 'PSE', 'PSE-771042', 'web', NULL, NULL, '1102395463', 'Kinetika Cabecera'),
    ('KS-1007', '2026-10-09 12:15', 'ENTREGADO', '2026-10-10 07:00', 'TARJETA', 'TRX-771049', 'ios', '3.4.0', NULL, '66038288', 'Kinetika Chapinero'),
    ('KS-1008', '2026-10-10 08:30', 'ENTREGADO', '2026-10-11 12:30', 'PSE', 'PSE-771056', 'ios', '3.4.0', NULL, '87203806', U&'Kinetika Ca\00F1averal'),
    ('KS-1009', '2026-10-11 19:00', 'ENTREGADO', '2026-10-12 07:00', 'TRANSFERENCIA', 'TRX-771063', 'ios', '3.4.0', NULL, '37772769', 'Kinetika El Poblado'),
    ('KS-1010', '2026-10-12 09:30', 'CANCELADO', NULL, 'TARJETA', 'TRX-771070', 'ios', '3.4.0', NULL, '1102208047', 'Kinetika El Poblado'),
    ('KS-1011', '2026-10-13 14:15', 'ENTREGADO', '2026-10-14 09:15', 'TRANSFERENCIA', 'TRX-771077', 'android', '3.4.0', NULL, '47688640', U&'Kinetika Ca\00F1averal'),
    ('KS-1012', '2026-10-14 09:15', 'ENTREGADO', '2026-10-15 07:00', 'TRANSFERENCIA', 'TRX-771084', 'android', '3.4.0', NULL, '78964348', 'Kinetika Chapinero'),
    ('KS-1013', '2026-10-14 18:00', 'ENTREGADO', '2026-10-15 09:10', 'TARJETA', 'TRX-771091', 'android', '3.3.2', NULL, '45715822', 'Kinetika Cabecera'),
    ('KS-1014', '2026-10-15 07:15', 'ENTREGADO', '2026-10-16 07:30', 'PSE', 'PSE-771098', 'ios', '3.3.1', NULL, '1097251889', 'Kinetika El Poblado'),
    ('KS-1015', '2026-10-16 10:30', 'ENTREGADO', '2026-10-17 07:30', 'EFECTIVO', NULL, 'ios', '3.3.1', NULL, '1096069695', 'Kinetika Chapinero'),
    ('KS-1016', '2026-10-17 10:00', 'ENTREGADO', '2026-10-17 12:00', 'TARJETA', 'TRX-771112', 'android', '3.3.2', NULL, '87203806', U&'Kinetika Ca\00F1averal'),
    ('KS-1017', '2026-10-18 08:15', 'ENTREGADO', '2026-10-18 19:15', 'TRANSFERENCIA', 'TRX-771119', 'android', '3.3.2', 'KINETIKA10', '78964348', 'Kinetika Chapinero'),
    ('KS-1018', '2026-10-19 10:45', 'ENTREGADO', '2026-10-20 12:45', 'TARJETA', 'TRX-771126', 'android', '3.3.2', 'KINETIKA10', '1095854514', 'Kinetika Chapinero'),
    ('KS-1019', '2026-10-20 14:15', 'ENTREGADO', '2026-10-21 10:15', 'PSE', 'PSE-771133', 'android', '3.4.0', 'KINETIKA10', '91780208', 'Kinetika Chapinero'),
    ('KS-1020', '2026-10-22 15:30', 'ENTREGADO', '2026-10-23 07:00', 'PSE', 'PSE-771140', 'ios', '3.3.1', NULL, '45715822', 'Kinetika Cabecera'),
    ('KS-1021', '2026-10-23 12:45', 'ENTREGADO', '2026-10-24 07:30', 'TRANSFERENCIA', 'TRX-771147', 'android', '3.4.0', NULL, '1097705964', U&'Kinetika Ca\00F1averal'),
    ('KS-1022', '2026-10-24 09:30', 'ENTREGADO', '2026-10-25 09:30', 'TARJETA', 'TRX-771154', 'ios', '3.4.0', NULL, '81373273', 'Kinetika El Poblado'),
    ('KS-1023', '2026-10-25 13:30', 'ENTREGADO', '2026-10-26 07:30', 'TARJETA', 'TRX-771161', 'android', '3.4.0', NULL, '37772769', 'Kinetika El Poblado'),
    ('KS-1024', '2026-10-26 19:00', 'ENTREGADO', '2026-10-27 20:00', 'PSE', 'PSE-771168', 'web', NULL, NULL, '41962670', U&'Kinetika Ca\00F1averal'),
    ('KS-1025', '2026-10-27 12:15', 'ENTREGADO', '2026-10-28 07:00', 'TARJETA', 'TRX-771175', 'ios', '3.4.0', NULL, '59340160', U&'Kinetika Ca\00F1averal'),
    ('KS-1026', '2026-10-28 07:00', 'ENTREGADO', '2026-10-29 07:00', 'PSE', 'PSE-771182', 'android', '3.3.2', NULL, '91780208', 'Kinetika Chapinero'),
    ('KS-1027', '2026-10-29 09:45', 'ENTREGADO', '2026-10-29 20:45', 'PSE', 'PSE-771189', 'android', '3.4.0', NULL, '53288108', U&'Kinetika Ca\00F1averal'),
    ('KS-1028', '2026-10-30 16:00', 'ENTREGADO', '2026-10-31 09:00', 'TARJETA', 'TRX-771196', 'ios', '3.4.0', NULL, '1097705964', U&'Kinetika Ca\00F1averal'),
    ('KS-1029', '2026-10-31 07:00', 'ENTREGADO', '2026-10-31 09:00', 'TARJETA', 'TRX-771203', 'web', NULL, NULL, '1097705964', U&'Kinetika Ca\00F1averal'),
    ('KS-1030', '2026-11-01 13:00', 'ENTREGADO', '2026-11-02 06:00', 'PSE', 'PSE-771210', 'ios', '3.3.1', NULL, '1101025421', U&'Kinetika Ca\00F1averal'),
    ('KS-1031', '2026-11-02 17:45', 'ENTREGADO', '2026-11-03 19:45', 'TRANSFERENCIA', 'TRX-771217', 'android', '3.3.2', NULL, '81373273', 'Kinetika El Poblado'),
    ('KS-1032', '2026-11-03 11:30', 'ENTREGADO', '2026-11-04 07:30', 'TARJETA', 'TRX-771224', 'android', '3.4.0', NULL, '1100087377', 'Kinetika El Poblado'),
    ('KS-1033', '2026-11-04 12:00', 'CANCELADO', NULL, 'TRANSFERENCIA', 'TRX-771231', 'web', NULL, NULL, '87203806', U&'Kinetika Ca\00F1averal'),
    ('KS-1034', '2026-11-05 13:45', 'ENTREGADO', '2026-11-06 07:30', 'PSE', 'PSE-771238', 'web', NULL, NULL, '45715822', 'Kinetika Cabecera'),
    ('KS-1035', '2026-11-06 18:30', 'ENTREGADO', '2026-11-08 07:30', 'PSE', 'PSE-771245', 'web', NULL, NULL, '59340160', U&'Kinetika Ca\00F1averal'),
    ('KS-1036', '2026-11-07 08:00', 'ENTREGADO', '2026-11-08 07:00', 'TARJETA', 'TRX-771252', 'android', '3.4.0', NULL, '47688640', U&'Kinetika Ca\00F1averal'),
    ('KS-1037', '2026-11-09 14:15', 'ENTREGADO', '2026-11-10 09:15', 'TRANSFERENCIA', 'TRX-771259', 'ios', '3.3.1', NULL, '1096807386', 'Kinetika Chapinero'),
    ('KS-1038', '2026-11-10 11:45', 'ENTREGADO', '2026-11-11 07:00', 'TARJETA', 'TRX-771266', 'ios', '3.4.0', 'KINETIKA10', '57992774', 'Kinetika Chapinero'),
    ('KS-1039', '2026-11-11 07:30', 'ENTREGADO', '2026-11-11 13:30', 'TRANSFERENCIA', 'TRX-771273', 'android', '3.4.0', NULL, '78630002', U&'Kinetika Ca\00F1averal'),
    ('KS-1040', '2026-11-12 12:30', 'ENTREGADO', '2026-11-13 07:00', 'EFECTIVO', NULL, 'ios', '3.3.1', 'KINETIKA10', '42473210', 'Kinetika Chapinero'),
    ('KS-1041', '2026-11-13 16:00', 'ENTREGADO', '2026-11-13 18:00', 'PSE', 'PSE-771287', 'web', NULL, NULL, '59340160', U&'Kinetika Ca\00F1averal'),
    ('KS-1042', '2026-11-14 15:00', 'ENTREGADO', '2026-11-15 17:00', 'TARJETA', 'TRX-771294', 'ios', '3.3.1', NULL, '1099115947', U&'Kinetika Ca\00F1averal'),
    ('KS-1043', '2026-11-15 18:45', 'ENTREGADO', '2026-11-16 12:45', 'EFECTIVO', NULL, 'android', '3.4.0', NULL, '87203806', U&'Kinetika Ca\00F1averal'),
    ('KS-1044', '2026-11-16 19:00', 'ENTREGADO', '2026-11-17 07:30', 'EFECTIVO', NULL, 'android', '3.4.0', NULL, '72928699', 'Kinetika Cabecera'),
    ('KS-1045', '2026-11-17 18:30', 'ENTREGADO', '2026-11-18 07:00', 'TARJETA', 'TRX-771315', 'android', '3.4.0', NULL, '72904578', 'Kinetika Chapinero'),
    ('KS-1046', '2026-11-18 14:30', 'ENTREGADO', '2026-11-19 07:00', 'TARJETA', 'TRX-771322', 'ios', '3.4.0', NULL, '1101833501', 'Kinetika El Poblado'),
    ('KS-1047', '2026-11-18 19:30', 'CANCELADO', NULL, 'TARJETA', 'TRX-771329', 'ios', '3.4.0', NULL, '1102560233', 'Kinetika Cabecera'),
    ('KS-1048', '2026-11-19 10:00', 'ENTREGADO', '2026-11-19 20:00', 'PSE', 'PSE-771336', 'android', '3.3.2', NULL, '87203806', U&'Kinetika Ca\00F1averal'),
    ('KS-1049', '2026-11-20 11:45', 'ENTREGADO', '2026-11-21 07:00', 'PSE', 'PSE-771343', 'android', '3.4.0', NULL, '75745198', 'Kinetika Cabecera'),
    ('KS-1050', '2026-11-21 10:15', 'ENTREGADO', '2026-11-22 07:00', 'TARJETA', 'TRX-771350', 'android', '3.4.0', NULL, '47647893', 'Kinetika Cabecera'),
    ('KS-1051', '2026-11-22 07:15', 'ENTREGADO', '2026-11-23 08:15', 'TARJETA', 'TRX-771357', 'ios', '3.3.1', NULL, '1095854514', 'Kinetika El Poblado'),
    ('KS-1052', '2026-11-23 08:30', 'ENTREGADO', '2026-11-23 16:30', 'EFECTIVO', NULL, 'web', NULL, NULL, '1101184245', 'Kinetika Chapinero'),
    ('KS-1053', '2026-11-24 10:15', 'ENTREGADO', '2026-11-24 17:15', 'TARJETA', 'TRX-771371', 'android', '3.4.0', NULL, '1097251889', 'Kinetika Chapinero'),
    ('KS-1054', '2026-11-25 19:15', 'ENTREGADO', '2026-11-27 07:00', 'PSE', 'PSE-771378', 'ios', '3.3.1', 'KINETIKA10', '45092853', 'Kinetika El Poblado'),
    ('KS-1055', '2026-11-27 08:20', 'PENDIENTE', NULL, 'TRANSFERENCIA', 'TRX-771385', 'android', '3.4.0', 'BLACKFIT', '72865305', 'Kinetika Cabecera'),
    ('KS-1056', '2026-11-27 18:40', 'PENDIENTE', NULL, 'TARJETA', 'TRX-771392', 'ios', '3.4.0', 'BLACKFIT', '42473210', 'Kinetika Chapinero'),
    ('KS-1057', '2026-11-28 09:05', 'PENDIENTE', NULL, 'TARJETA', 'TRX-771399', 'web', NULL, NULL, '1095262524', U&'Kinetika Ca\00F1averal'),
    ('KS-1058', '2026-11-28 20:15', 'PENDIENTE', NULL, 'PSE', 'PSE-771406', 'android', '3.3.2', NULL, '45092853', 'Kinetika El Poblado'),
    ('KS-1059', '2026-11-29 10:00', 'PENDIENTE', NULL, 'TARJETA', 'TRX-771413', 'android', '3.4.0', 'BLACKFIT', '1101337557', 'Kinetika Cabecera'),
    ('KS-1060', '2026-11-29 16:45', 'PENDIENTE', NULL, 'EFECTIVO', NULL, 'ios', '3.3.1', NULL, '78964348', 'Kinetika Chapinero')
) AS v (order_number, ordered_at, status, delivered_at, payment_method, payment_reference,
        app_os, app_version, coupon_code, member_document, branch)
JOIN commerce.members m ON m.document_number = v.member_document
JOIN org.branches b ON b.name = v.branch
ORDER BY v.order_number;

-- unit_price es el precio COBRADO (puede ser menor que el de catalogo por los cupones)
INSERT INTO store.order_items (quantity, unit_price, order_id, product_id)
SELECT v.quantity, v.unit_price, o.id, p.id
FROM (VALUES
    ('KS-1001', 'SUP-WHEY-1K', 2, 189900),
    ('KS-1001', 'ACC-BANDAS', 2, 69900),
    ('KS-1001', 'BEB-ISO-600', 4, 6900),
    ('KS-1002', 'ACC-BANDAS', 1, 69900),
    ('KS-1003', 'SUP-WHEY-1K', 2, 189900),
    ('KS-1004', 'SUP-COLA-300', 1, 79900),
    ('KS-1004', 'ACC-SHAKER', 2, 24900),
    ('KS-1004', 'BEB-ISO-600', 6, 6900),
    ('KS-1005', 'BEB-ISO-600', 6, 6210),
    ('KS-1005', 'ACC-SHAKER', 1, 22410),
    ('KS-1006', 'SUP-WHEY-1K', 1, 189900),
    ('KS-1006', 'BEB-AGUA-1L', 2, 4500),
    ('KS-1007', 'BEB-AGUA-1L', 2, 4500),
    ('KS-1007', 'BEB-ISO-600', 4, 6900),
    ('KS-1008', 'SUP-WHEY-1K', 1, 189900),
    ('KS-1008', 'ACC-GUANTES', 2, 59900),
    ('KS-1009', 'SUP-CREA-300', 2, 119900),
    ('KS-1009', 'BEB-ISO-600', 6, 6900),
    ('KS-1010', 'BEB-ISO-600', 6, 6900),
    ('KS-1011', 'SUP-BCAA-250', 1, 89900),
    ('KS-1011', 'ACC-BANDAS', 1, 69900),
    ('KS-1011', 'BEB-ISO-600', 6, 6900),
    ('KS-1012', 'BEB-PROT-330', 2, 12900),
    ('KS-1013', 'SUP-COLA-300', 1, 79900),
    ('KS-1013', 'ROP-LEGG', 1, 89900),
    ('KS-1014', 'SUP-PRE-300', 2, 109900),
    ('KS-1014', 'BEB-AGUA-1L', 4, 4500),
    ('KS-1015', 'BEB-PROT-330', 4, 12900),
    ('KS-1016', 'ACC-GUANTES', 1, 59900),
    ('KS-1016', 'BEB-AGUA-1L', 4, 4500),
    ('KS-1017', 'SUP-COLA-300', 1, 71910),
    ('KS-1017', 'ROP-CAMI-DRY', 1, 58410),
    ('KS-1017', 'ROP-LEGG', 1, 80910),
    ('KS-1018', 'ACC-GUANTES', 1, 53910),
    ('KS-1019', 'SUP-CREA-300', 2, 107910),
    ('KS-1019', 'BEB-PROT-330', 6, 11610),
    ('KS-1020', 'ROP-LEGG', 1, 89900),
    ('KS-1021', 'ROP-CAMI-DRY', 2, 64900),
    ('KS-1021', 'BEB-AGUA-1L', 4, 4500),
    ('KS-1022', 'SUP-BCAA-250', 2, 89900),
    ('KS-1022', 'BEB-AGUA-1L', 2, 4500),
    ('KS-1023', 'SUP-BCAA-250', 1, 89900),
    ('KS-1023', 'ACC-SHAKER', 2, 24900),
    ('KS-1024', 'SUP-WHEY-1K', 1, 189900),
    ('KS-1025', 'BEB-PROT-330', 2, 12900),
    ('KS-1026', 'BEB-ISO-600', 4, 6900),
    ('KS-1027', 'SUP-WHEY-1K', 1, 189900),
    ('KS-1027', 'BEB-ISO-600', 6, 6900),
    ('KS-1028', 'ACC-SHAKER', 1, 24900),
    ('KS-1029', 'SUP-CREA-300', 2, 119900),
    ('KS-1029', 'ACC-SHAKER', 1, 24900),
    ('KS-1030', 'BEB-ISO-600', 6, 6900),
    ('KS-1031', 'SUP-BCAA-250', 2, 89900),
    ('KS-1031', 'BEB-AGUA-1L', 4, 4500),
    ('KS-1031', 'ACC-GUANTES', 1, 59900),
    ('KS-1032', 'SUP-WHEY-2K', 1, 339900),
    ('KS-1032', 'BEB-ISO-600', 4, 6900),
    ('KS-1032', 'BEB-PROT-330', 2, 12900),
    ('KS-1033', 'ROP-CAMI-DRY', 1, 64900),
    ('KS-1034', 'SUP-CREA-300', 1, 119900),
    ('KS-1034', 'BEB-PROT-330', 4, 12900),
    ('KS-1034', 'ACC-BANDAS', 1, 69900),
    ('KS-1035', 'ACC-SHAKER', 2, 24900),
    ('KS-1036', 'SUP-CREA-300', 1, 119900),
    ('KS-1037', 'SUP-PRE-300', 1, 109900),
    ('KS-1038', 'SUP-PRE-300', 1, 98910),
    ('KS-1038', 'BEB-AGUA-1L', 2, 4050),
    ('KS-1038', 'ACC-BANDAS', 2, 62910),
    ('KS-1039', 'SUP-CREA-300', 1, 119900),
    ('KS-1039', 'ROP-CAMI-DRY', 1, 64900),
    ('KS-1039', 'BEB-ISO-600', 4, 6900),
    ('KS-1040', 'BEB-PROT-330', 4, 11610),
    ('KS-1041', 'ACC-GUANTES', 1, 59900),
    ('KS-1042', 'SUP-WHEY-1K', 1, 189900),
    ('KS-1043', 'ACC-SHAKER', 1, 24900),
    ('KS-1044', 'SUP-CREA-300', 2, 119900),
    ('KS-1044', 'BEB-ISO-600', 4, 6900),
    ('KS-1044', 'ACC-BANDAS', 2, 69900),
    ('KS-1045', 'SUP-WHEY-1K', 1, 189900),
    ('KS-1045', 'ACC-GUANTES', 2, 59900),
    ('KS-1046', 'SUP-BCAA-250', 1, 89900),
    ('KS-1046', 'ACC-GUANTES', 1, 59900),
    ('KS-1047', 'ROP-LEGG', 1, 89900),
    ('KS-1048', 'SUP-CREA-300', 1, 119900),
    ('KS-1048', 'ACC-GUANTES', 2, 59900),
    ('KS-1049', 'ACC-BANDAS', 1, 69900),
    ('KS-1050', 'SUP-CREA-300', 2, 119900),
    ('KS-1050', 'BEB-PROT-330', 6, 12900),
    ('KS-1051', 'ACC-SHAKER', 2, 24900),
    ('KS-1052', 'SUP-BCAA-250', 2, 89900),
    ('KS-1052', 'BEB-PROT-330', 6, 12900),
    ('KS-1052', 'ACC-BANDAS', 1, 69900),
    ('KS-1053', 'SUP-CREA-300', 1, 119900),
    ('KS-1054', 'SUP-WHEY-2K', 1, 305910),
    ('KS-1054', 'ACC-SHAKER', 1, 22410),
    ('KS-1055', 'SUP-WHEY-1K', 1, 161415),
    ('KS-1055', 'ACC-SHAKER', 1, 21165),
    ('KS-1056', 'SUP-CREA-300', 1, 101915),
    ('KS-1056', 'SUP-PRE-300', 3, 93415),
    ('KS-1057', 'BEB-ISO-600', 6, 6900),
    ('KS-1057', 'ACC-GUANTES', 1, 59900),
    ('KS-1058', 'SUP-BCAA-250', 1, 89900),
    ('KS-1059', 'ROP-CAMI-DRY', 2, 55165),
    ('KS-1060', 'SUP-WHEY-2K', 1, 339900),
    ('KS-1060', 'BEB-PROT-330', 4, 12900)
) AS v (order_number, sku, quantity, unit_price)
JOIN store.orders o ON o.order_number = v.order_number
JOIN store.products p ON p.sku = v.sku
ORDER BY o.id, p.id;

-- Kardex: una entrada inicial por cada renglon de inventario con unidades
INSERT INTO store.stock_movements (moved_at, movement_type, quantity, reason, branch_stock_id)
SELECT TIMESTAMP '2026-11-30 06:00', 'INVENTARIO_INICIAL', bs.quantity, U&'Conteo f\00EDsico del 30 de noviembre', bs.id
FROM store.branch_stock bs
WHERE bs.quantity > 0
ORDER BY bs.id;

ALTER TABLE store.order_items ENABLE TRIGGER USER;

-- #####################################################################
-- CONTROL: todas las filas deben decir OK
-- #####################################################################
SELECT c.tabla, c.filas, c.esperado,
       CASE WHEN c.filas = c.esperado OR (c.minimo AND c.filas > c.esperado) THEN 'OK' ELSE 'REVISAR' END AS control
FROM (
    SELECT 1 AS orden, 'org.branches' AS tabla, (SELECT COUNT(*) FROM org.branches) AS filas, 5 AS esperado, FALSE AS minimo
    UNION ALL SELECT 2, 'commerce.members', (SELECT COUNT(*) FROM commerce.members), 80, TRUE
    UNION ALL SELECT 3, 'training.routines', (SELECT COUNT(*) FROM training.routines), 38, TRUE
    UNION ALL SELECT 4, 'store.products', (SELECT COUNT(*) FROM store.products), 16, FALSE
    UNION ALL SELECT 5, 'store.branch_stock', (SELECT COUNT(*) FROM store.branch_stock), 55, FALSE
    UNION ALL SELECT 6, 'store.orders', (SELECT COUNT(*) FROM store.orders), 60, FALSE
    UNION ALL SELECT 7, 'store.order_items', (SELECT COUNT(*) FROM store.order_items), 105, FALSE
    UNION ALL SELECT 8, 'store.stock_movements', (SELECT COUNT(*) FROM store.stock_movements), 53, FALSE
) AS c
ORDER BY c.orden;
