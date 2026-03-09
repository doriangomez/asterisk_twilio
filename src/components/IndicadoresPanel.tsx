import type { Indicadores } from '../types';

interface IndicadoresPanelProps {
  indicadores: Indicadores;
}

export function IndicadoresPanel({ indicadores }: IndicadoresPanelProps) {
  const { total, aprobados, entregados, en_revision, rechazados, pendientes, cumplimiento } = indicadores;

  return (
    <div className="indicadores-panel">
      <div className="indicadores-grid">
        <div className="indicador">
          <span className="indicador-valor">{total}</span>
          <span className="indicador-label">Requisitos totales</span>
        </div>
        <div className="indicador">
          <span className="indicador-valor">{aprobados}</span>
          <span className="indicador-label">Aprobados</span>
        </div>
        <div className="indicador">
          <span className="indicador-valor">{entregados}</span>
          <span className="indicador-label">Entregados</span>
        </div>
        <div className="indicador">
          <span className="indicador-valor">{en_revision}</span>
          <span className="indicador-label">En revisión</span>
        </div>
        <div className="indicador">
          <span className="indicador-valor">{rechazados}</span>
          <span className="indicador-label">Rechazados</span>
        </div>
        <div className="indicador">
          <span className="indicador-valor">{pendientes}</span>
          <span className="indicador-label">Pendientes</span>
        </div>
      </div>

      <div className="cumplimiento-block">
        <div className="cumplimiento-header">
          <span>Cumplimiento</span>
          <span className="cumplimiento-valor">{cumplimiento}%</span>
        </div>
        <div className="progress-bar">
          <div
            className="progress-fill"
            style={{ width: `${cumplimiento}%` }}
          />
        </div>
      </div>
    </div>
  );
}
