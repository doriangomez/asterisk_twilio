import { ESTADO_CONFIG } from '../types';
import type { EstadoRequisito } from '../types';

interface EstadoBadgeProps {
  estado: EstadoRequisito;
}

export function EstadoBadge({ estado }: EstadoBadgeProps) {
  const config = ESTADO_CONFIG[estado];
  return (
    <span
      className="estado-badge"
      style={{
        backgroundColor: `${config.color}22`,
        color: config.color,
        borderColor: config.color,
      }}
    >
      <span className="estado-emoji">{config.emoji}</span>
      {config.label}
    </span>
  );
}
