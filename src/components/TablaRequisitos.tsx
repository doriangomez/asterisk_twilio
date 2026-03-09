import { EstadoBadge } from './EstadoBadge';
import type { Requisito } from '../types';

interface TablaRequisitosProps {
  requisitos: Requisito[];
  onCambiarEstado?: (id: number, nuevoEstado: string) => void;
  estadosSiguientes?: Record<string, string[]>;
}

export function TablaRequisitos({ requisitos, onCambiarEstado, estadosSiguientes }: TablaRequisitosProps) {
  if (requisitos.length === 0) {
    return (
      <div className="tabla-vacia">
        No hay requisitos registrados. Agrega uno con el formulario.
      </div>
    );
  }

  return (
    <div className="tabla-wrapper">
      <table className="tabla-requisitos">
        <thead>
          <tr>
            <th>Nombre</th>
            <th>Versión</th>
            <th>Entrega</th>
            <th>Estado</th>
            <th>Descripción</th>
            <th>Reprocesos</th>
            {onCambiarEstado && <th>Acciones</th>}
          </tr>
        </thead>
        <tbody>
          {requisitos.map((r) => (
            <tr key={r.id}>
              <td className="col-nombre">{r.nombre}</td>
              <td>{r.version}</td>
              <td>{r.entrega || '—'}</td>
              <td>
                <EstadoBadge estado={r.estado} />
              </td>
              <td className="col-descripcion">{r.descripcion || '—'}</td>
              <td className="col-reprocesos">{r.reprocesos}</td>
              {onCambiarEstado && (
                <td>
                  {estadosSiguientes?.[r.estado]?.length ? (
                    <select
                      value=""
                      onChange={(e) => {
                        const v = e.target.value;
                        if (v) onCambiarEstado(r.id, v);
                        e.target.value = '';
                      }}
                      className="select-estado"
                    >
                      <option value="">Cambiar estado...</option>
                      {estadosSiguientes[r.estado].map((est) => (
                        <option key={est} value={est}>
                          {est}
                        </option>
                      ))}
                    </select>
                  ) : (
                    '—'
                  )}
                </td>
              )}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
