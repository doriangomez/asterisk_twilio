export type EstadoRequisito = 'borrador' | 'definido' | 'en_revision' | 'aprobado' | 'rechazado' | 'entregado';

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

export interface Indicadores {
  total: number;
  aprobados: number;
  entregados: number;
  en_revision: number;
  rechazados: number;
  pendientes: number;
  cumplimiento: number;
}

export const ESTADO_CONFIG: Record<EstadoRequisito, { label: string; emoji: string; color: string }> = {
  borrador: { label: 'Borrador', emoji: '⚪', color: '#94a3b8' },
  definido: { label: 'Definido', emoji: '⚪', color: '#64748b' },
  en_revision: { label: 'En revisión', emoji: '🟡', color: '#eab308' },
  aprobado: { label: 'Aprobado', emoji: '🟢', color: '#22c55e' },
  rechazado: { label: 'Rechazado', emoji: '🔴', color: '#ef4444' },
  entregado: { label: 'Entregado', emoji: '🔵', color: '#3b82f6' },
};
