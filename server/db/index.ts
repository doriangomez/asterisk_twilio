import Database from 'better-sqlite3';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const __dirname = dirname(fileURLToPath(import.meta.url));
export const db = new Database(join(__dirname, 'requisitos.db'));

export type EstadoRequisito = 'borrador' | 'definido' | 'en_revision' | 'aprobado' | 'rechazado' | 'entregado';

export const FLUJO_ESTADOS: Record<EstadoRequisito, EstadoRequisito[]> = {
  borrador: ['definido'],
  definido: ['en_revision'],
  en_revision: ['aprobado', 'rechazado'],
  aprobado: ['entregado'],
  rechazado: ['en_revision'],
  entregado: [],
};

export interface Requisito {
  id: number;
  proyecto_id: number;
  nombre: string;
  version: string;
  entrega: string | null;
  estado: EstadoRequisito;
  descripcion: string | null;
  reprocesos: number;
  created_at: string;
  updated_at: string;
}

export function getRequisitos(proyectoId: number): Requisito[] {
  return db.prepare(`
    SELECT id, proyecto_id, nombre, version, entrega, estado, descripcion, reprocesos, created_at, updated_at
    FROM requisitos WHERE proyecto_id = ?
    ORDER BY id
  `).all(proyectoId) as Requisito[];
}

export function getRequisito(id: number): Requisito | undefined {
  return db.prepare('SELECT * FROM requisitos WHERE id = ?').get(id) as Requisito | undefined;
}

export function crearRequisito(data: Omit<Requisito, 'id' | 'reprocesos' | 'created_at' | 'updated_at'>): Requisito {
  const result = db.prepare(`
    INSERT INTO requisitos (proyecto_id, nombre, version, entrega, estado, descripcion, reprocesos)
    VALUES (?, ?, ?, ?, ?, ?, 0)
  `).run(data.proyecto_id, data.nombre, data.version || '1.0', data.entrega || null, data.estado || 'borrador', data.descripcion || null);
  const req = getRequisito(result.lastInsertRowid as number)!;
  registrarAuditoria(req.id, null, req.estado);
  return req;
}

export function actualizarRequisito(id: number, data: Partial<Pick<Requisito, 'nombre' | 'version' | 'entrega' | 'estado' | 'descripcion'>>): Requisito | null {
  const actual = getRequisito(id);
  if (!actual) return null;

  const nuevoEstado = data.estado ?? actual.estado;
  let reprocesos = actual.reprocesos;

  if (nuevoEstado !== actual.estado) {
    registrarAuditoria(id, actual.estado, nuevoEstado);
    if (nuevoEstado === 'en_revision' && actual.estado !== 'en_revision') {
      reprocesos = actual.reprocesos + 1;
    }
  }

  db.prepare(`
    UPDATE requisitos SET
      nombre = COALESCE(?, nombre),
      version = COALESCE(?, version),
      entrega = COALESCE(?, entrega),
      estado = ?,
      descripcion = COALESCE(?, descripcion),
      reprocesos = ?,
      updated_at = CURRENT_TIMESTAMP
    WHERE id = ?
  `).run(data.nombre ?? actual.nombre, data.version ?? actual.version, data.entrega ?? actual.entrega, nuevoEstado, data.descripcion ?? actual.descripcion, reprocesos, id);

  return getRequisito(id)!;
}

export function cambiarEstado(id: number, nuevoEstado: EstadoRequisito): Requisito | null {
  const actual = getRequisito(id);
  if (!actual) return null;
  const permitidos = FLUJO_ESTADOS[actual.estado];
  if (!permitidos.includes(nuevoEstado)) return null;
  return actualizarRequisito(id, { estado: nuevoEstado });
}

function registrarAuditoria(requisitoId: number, estadoAnterior: string | null, estadoNuevo: string): void {
  db.prepare(`
    INSERT INTO requisito_auditoria (requisito_id, estado_anterior, estado_nuevo)
    VALUES (?, ?, ?)
  `).run(requisitoId, estadoAnterior, estadoNuevo);
}

export function getIndicadores(proyectoId: number) {
  const rows = db.prepare(`
    SELECT estado, COUNT(*) as count FROM requisitos WHERE proyecto_id = ? GROUP BY estado
  `).all(proyectoId) as { estado: string; count: number }[];

  const total = rows.reduce((s, r) => s + r.count, 0);
  const aprobados = rows.find(r => r.estado === 'aprobado')?.count ?? 0;
  const entregados = rows.find(r => r.estado === 'entregado')?.count ?? 0;
  const enRevision = rows.find(r => r.estado === 'en_revision')?.count ?? 0;
  const rechazados = rows.find(r => r.estado === 'rechazado')?.count ?? 0;
  const pendientes = total - aprobados - entregados - enRevision - rechazados;

  const cumplimiento = total > 0 ? Math.round(((aprobados + entregados) / total) * 100) : 0;

  return {
    total,
    aprobados,
    entregados,
    en_revision: enRevision,
    rechazados,
    pendientes,
    cumplimiento,
  };
}
