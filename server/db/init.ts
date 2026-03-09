import Database from 'better-sqlite3';
import { readFileSync } from 'fs';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const dbPath = join(__dirname, 'requisitos.db');
const db = new Database(dbPath);

const schema = readFileSync(join(__dirname, 'schema.sql'), 'utf-8');
db.exec(schema);

// Datos de ejemplo
const proyecto = db.prepare('SELECT id FROM proyectos LIMIT 1').get();
if (!proyecto) {
  db.exec(`
    INSERT INTO proyectos (nombre) VALUES ('Proyecto Demo');
    INSERT INTO requisitos (proyecto_id, nombre, version, entrega, estado, descripcion, reprocesos) VALUES
      (1, 'Reporte Leads', '1.0', '2025-02-10', 'aprobado', 'Reporte de captación de leads', 0),
      (1, 'Canales contacto', '1.0', '2025-02-10', 'entregado', 'Integración multicanal', 1),
      (1, 'Dashboard ventas', '1.0', '2025-02-15', 'en_revision', 'Panel de métricas de ventas', 2),
      (1, 'API webhooks', '1.0', '2025-02-20', 'definido', 'Endpoints para notificaciones', 0),
      (1, 'Exportación PDF', '1.0', '2025-02-25', 'borrador', 'Generación de reportes en PDF', 0);
  `);
  console.log('Base de datos inicializada con datos de ejemplo');
}

db.close();
console.log('DB init completado');
