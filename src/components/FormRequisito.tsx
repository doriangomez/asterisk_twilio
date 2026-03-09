import { useState } from 'react';

interface FormRequisitoProps {
  onSubmit: (data: { nombre: string; version: string; entrega: string; descripcion: string }) => void;
}

export function FormRequisito({ onSubmit }: FormRequisitoProps) {
  const [nombre, setNombre] = useState('');
  const [version, setVersion] = useState('1.0');
  const [entrega, setEntrega] = useState('');
  const [descripcion, setDescripcion] = useState('');

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!nombre.trim()) return;
    onSubmit({ nombre: nombre.trim(), version: version.trim() || '1.0', entrega: entrega.trim(), descripcion: descripcion.trim() });
    setNombre('');
    setVersion('1.0');
    setEntrega('');
    setDescripcion('');
  };

  return (
    <form className="form-requisito" onSubmit={handleSubmit}>
      <h3>Nuevo requisito</h3>
      <div className="form-grid">
        <div className="form-group">
          <label htmlFor="nombre">Nombre *</label>
          <input
            id="nombre"
            type="text"
            value={nombre}
            onChange={(e) => setNombre(e.target.value)}
            placeholder="Ej: Reporte Leads"
            required
          />
        </div>
        <div className="form-group">
          <label htmlFor="version">Versión</label>
          <input
            id="version"
            type="text"
            value={version}
            onChange={(e) => setVersion(e.target.value)}
            placeholder="1.0"
          />
        </div>
        <div className="form-group">
          <label htmlFor="entrega">Entrega</label>
          <input
            id="entrega"
            type="text"
            value={entrega}
            onChange={(e) => setEntrega(e.target.value)}
            placeholder="Ej: 10 Feb"
          />
        </div>
      </div>
      <div className="form-group">
        <label htmlFor="descripcion">Descripción</label>
        <textarea
          id="descripcion"
          value={descripcion}
          onChange={(e) => setDescripcion(e.target.value)}
          placeholder="Descripción del requisito"
          rows={2}
        />
      </div>
      <button type="submit" className="btn-primary">Agregar requisito</button>
    </form>
  );
}
