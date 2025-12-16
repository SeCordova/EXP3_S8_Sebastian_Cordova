-- CASO 1 : CREACION DE USUARIOS, ROLES Y PRIVILEGIOS 

--ELIMINAR SINONIMOS PUBLICOS SI EXISTEN 

BEGIN
  EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM syn_libro';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1432 THEN RAISE; END IF; 
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM syn_prestamo';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1432 THEN RAISE; END IF;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM syn_alumno';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1432 THEN RAISE; END IF;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM syn_carrera';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1432 THEN RAISE; END IF;
END;
/
BEGIN
  EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM syn_ejemplar';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -1432 THEN RAISE; END IF;
END;
/

-- CREAR USUARIOS
CREATE USER PRY2205_USER1
IDENTIFIED BY "Contraparauser1"
DEFAULT TABLESPACE users
TEMPORARY TABLESPACE temp
QUOTA UNLIMITED ON users;

CREATE USER PRY2205_USER2
IDENTIFIED BY "Contraparauser2"
DEFAULT TABLESPACE users
TEMPORARY TABLESPACE temp
QUOTA UNLIMITED ON users;

-- PRIVILEGIO PARA CONECTARSE
GRANT CREATE SESSION TO PRY2205_USER1;
GRANT CREATE SESSION TO PRY2205_USER2;

-- CREAR ROLES
CREATE ROLE PRY2205_ROL_D;
CREATE ROLE PRY2205_ROL_P;

-- PRIVILEGIOS PARA ROL DUEÑO DE DATOS
GRANT CREATE TABLE,
      CREATE VIEW,
      CREATE SYNONYM,
      CREATE PUBLIC SYNONYM
TO PRY2205_ROL_D;

-- PRIVILEGIOS PARA ROL DE PROCESO
GRANT CREATE TABLE,
      CREATE SEQUENCE,
      CREATE TRIGGER
TO PRY2205_ROL_P;

-- ASIGNAR ROLES A USUARIOS
GRANT PRY2205_ROL_D TO PRY2205_USER1;
GRANT PRY2205_ROL_P TO PRY2205_USER2;

-- CAMBIO DE USUARIO A DUEÑO DEL ESQUEMA 
CONNECT PRY2205_USER1/Contraparauser1;

-- SINONIMOS PRIVADOS SOLO PARA USER1 
CREATE SYNONYM syn_alumno   FOR alumno;
CREATE SYNONYM syn_carrera  FOR carrera;
CREATE SYNONYM syn_empleado FOR empleado;
CREATE SYNONYM syn_libro    FOR libro;
CREATE SYNONYM syn_editorial FOR editorial;
CREATE SYNONYM syn_autor    FOR autor;
CREATE SYNONYM syn_ejemplar FOR ejemplar;
CREATE SYNONYM syn_prestamo FOR prestamo;
CREATE SYNONYM syn_rebaja_multa FOR rebaja_multa;
CREATE SYNONYM syn_valor_multa  FOR valor_multa_prestamo;

--SINONIMOS PUBLICOS PARA QUE OTROS USUARIOS VEAN LOS DATOS 
CREATE PUBLIC SYNONYM syn_alumno   FOR PRY2205_USER1.alumno;
CREATE PUBLIC SYNONYM syn_carrera  FOR PRY2205_USER1.carrera;
CREATE PUBLIC SYNONYM syn_empleado FOR PRY2205_USER1.empleado;
CREATE PUBLIC SYNONYM syn_libro    FOR PRY2205_USER1.libro;
CREATE PUBLIC SYNONYM syn_ejemplar FOR PRY2205_USER1.ejemplar;
CREATE PUBLIC SYNONYM syn_prestamo FOR PRY2205_USER1.prestamo;
CREATE PUBLIC SYNONYM syn_rebaja_multa FOR PRY2205_USER1.rebaja_multa;
CREATE PUBLIC SYNONYM syn_valor_multa  FOR PRY2205_USER1.valor_multa_prestamo;

-- PERMISOS SOBRE TABLAS DE USER1 AL ROL P
GRANT SELECT ON alumno      TO PRY2205_ROL_P;
GRANT SELECT ON carrera     TO PRY2205_ROL_P;
GRANT SELECT ON empleado    TO PRY2205_ROL_P;
GRANT SELECT ON libro       TO PRY2205_ROL_P;
GRANT SELECT ON ejemplar    TO PRY2205_ROL_P;
GRANT SELECT ON prestamo    TO PRY2205_ROL_P;
GRANT SELECT ON rebaja_multa TO PRY2205_ROL_P;
GRANT SELECT ON valor_multa_prestamo TO PRY2205_ROL_P;

-- CREACION DE LA VISTA VW_DETALLE_MULTAS
CREATE OR REPLACE VIEW VW_DETALLE_MULTAS AS
SELECT
    p.prestamoid                                        AS id_prestamo,
    a.apaterno || ' ' || a.amaterno || ' ' || a.nombre  AS alumno,
    c.descripcion                                       AS carrera,
    l.libroid                                           AS id_libro,
    l.nombre_libro                                      AS nombre_libro,
    l.precio                                            AS valor_libro,
    p.fecha_termino                                     AS fecha_termino,
    p.fecha_entrega                                     AS fecha_entrega,
    (p.fecha_entrega - p.fecha_termino)                 AS dias_atraso,
    ROUND( (p.fecha_entrega - p.fecha_termino)
           * (l.precio * 0.03) )                        AS valor_multa,
    NVL(r.porc_rebaja_multa,0)                          AS porc_rebaja_multa,
    ROUND( (p.fecha_entrega - p.fecha_termino)
           * (l.precio * 0.03)
           * (1 - NVL(r.porc_rebaja_multa,0)/100) )     AS valor_multa_final
FROM   SYN_PRESTAMO        p
       JOIN SYN_ALUMNO     a ON a.alumnoid   = p.alumnoid
       JOIN SYN_CARRERA    c ON c.carreraid  = a.carreraid
       JOIN SYN_EJEMPLAR   e ON e.libroid    = p.libroid
                             AND e.ejemplarid = p.ejemplarid
       JOIN SYN_LIBRO      l ON l.libroid    = e.libroid
       LEFT JOIN SYN_REBAJA_MULTA r
                  ON r.carreraid = c.carreraid
WHERE  p.fecha_entrega IS NOT NULL
  AND  p.fecha_entrega > p.fecha_termino
  AND  EXTRACT(YEAR FROM p.fecha_termino) =
       EXTRACT(YEAR FROM ADD_MONTHS(TRUNC(SYSDATE,'YEAR'),-24));
       
-- OPTIMIZCION DE INDICES 

CREATE INDEX ix_prestamo_fechas
  ON prestamo (fecha_termino, fecha_entrega);

CREATE INDEX ix_prestamo_alumno
  ON prestamo (alumnoid);

CREATE INDEX ix_prestamo_ejemplar
  ON prestamo (libroid, ejemplarid);

CREATE INDEX ix_alumno_carrera
  ON alumno (carreraid);
  
-- CONECTAR USER 2 
CONNECT PRY2205_USER2/Contraparauser2;

--SECUENCIA RE-EJECUTABLE
BEGIN
  EXECUTE IMMEDIATE 'DROP SEQUENCE seq_control_stock';
EXCEPTION
  WHEN OTHERS THEN NULL;
END;
/

CREATE SEQUENCE seq_control_stock
  START WITH 1
  INCREMENT BY 1
  NOCACHE
  NOCYCLE;

--TABLA CONTROL_STOCK_LIBROS RE-EJECITABLE 

BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE control_stock_libros';
EXCEPTION
  WHEN OTHERS THEN NULL;
END;
/

CREATE TABLE control_stock_libros AS
SELECT
    MIN(seq_control_stock.NEXTVAL)                          AS correlativo,
    MIN(TO_CHAR(ADD_MONTHS(TRUNC(SYSDATE,'MM'),-24),'MM/YYYY')) AS fecha_proceso,

    l.libroid                                               AS id_libro,
    l.nombre_libro                                          AS nombre_libro,

    COUNT(DISTINCT e.ejemplarid)                            AS total_ejemplares,

    COUNT(DISTINCT CASE
         WHEN p.prestamoid IS NOT NULL THEN e.ejemplarid
    END)                                                    AS ejemplares_en_prestamo,

    COUNT(DISTINCT e.ejemplarid)
      - COUNT(DISTINCT CASE
            WHEN p.prestamoid IS NOT NULL THEN e.ejemplarid
        END)                                                AS ejemplares_disponibles,

    ROUND(
      100 * COUNT(DISTINCT CASE
              WHEN p.prestamoid IS NOT NULL THEN e.ejemplarid
           END)
      / NULLIF(COUNT(DISTINCT e.ejemplarid),0)
    )                                                       AS porc_ejemplares_prestamo,

    CASE
      WHEN (
        COUNT(DISTINCT e.ejemplarid)
        - COUNT(DISTINCT CASE
              WHEN p.prestamoid IS NOT NULL THEN e.ejemplarid
          END)
      ) > 2 THEN 'S'
      ELSE 'N'
    END                                                     AS indicador_stock
FROM syn_libro l
JOIN syn_ejemplar e
  ON e.libroid = l.libroid
LEFT JOIN syn_prestamo p
  ON p.libroid    = e.libroid
 AND p.ejemplarid = e.ejemplarid
 AND TRUNC(p.fecha_inicio,'MM') =
     ADD_MONTHS(TRUNC(SYSDATE,'MM'),-24)
 AND p.empleadoid IN (150,180,190)
GROUP BY
    l.libroid,
    l.nombre_libro;
