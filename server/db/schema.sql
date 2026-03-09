-- Módulo de Requisitos - Esquema de base de datos
-- Estados: borrador, definido, en_revision, aprobado, rechazado, entregado

CREATE TABLE IF NOT EXISTS proyectos (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  nombre TEXT NOT NULL,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS requisitos (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  proyecto_id INTEGER NOT NULL,
  nombre TEXT NOT NULL,
  version TEXT NOT NULL DEFAULT '1.0',
  entrega TEXT,
  estado TEXT NOT NULL DEFAULT 'borrador' CHECK(estado IN ('borrador', 'definido', 'en_revision', 'aprobado', 'rechazado', 'entregado')),
  descripcion TEXT,
  reprocesos INTEGER NOT NULL DEFAULT 0,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (proyecto_id) REFERENCES proyectos(id)
);

CREATE TABLE IF NOT EXISTS requisito_auditoria (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  requisito_id INTEGER NOT NULL,
  estado_anterior TEXT,
  estado_nuevo TEXT NOT NULL,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (requisito_id) REFERENCES requisitos(id)
);

CREATE INDEX idx_requisitos_proyecto ON requisitos(proyecto_id);
CREATE INDEX idx_requisitos_estado ON requisitos(estado);
CREATE INDEX idx_auditoria_requisito ON requisito_auditoria(requisito_id);
