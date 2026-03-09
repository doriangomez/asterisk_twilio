import { useState, useEffect } from 'react';
import { IndicadoresPanel } from './components/IndicadoresPanel';
import './App.css';
import { TablaRequisitos } from './components/TablaRequisitos';
import { FormRequisito } from './components/FormRequisito';
import type { Requisito, Indicadores } from './types';

const API = '/api';

export default function App() {
  const [requisitos, setRequisitos] = useState<Requisito[]>([]);
  const [indicadores, setIndicadores] = useState<Indicadores | null>(null);
  const [flujoEstados, setFlujoEstados] = useState<Record<string, string[]>>({});
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const cargar = async () => {
    try {
      setLoading(true);
      const [resReq, resFlujo] = await Promise.all([
        fetch(`${API}/requisitos`),
        fetch(`${API}/flujo-estados`),
      ]);
      if (!resReq.ok) throw new Error('Error al cargar requisitos');
      const { requisitos: reqs, indicadores: ind } = await resReq.json();
      setRequisitos(reqs);
      setIndicadores(ind);
      const flujo = await resFlujo.json();
      setFlujoEstados(flujo);
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Error desconocido');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    cargar();
  }, []);

  const agregarRequisito = async (data: { nombre: string; version: string; entrega: string; descripcion: string }) => {
    try {
      const res = await fetch(`${API}/requisitos`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(data),
      });
      if (!res.ok) throw new Error('Error al crear');
      await cargar();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Error');
    }
  };

  const cambiarEstado = async (id: number, nuevoEstado: string) => {
    try {
      const res = await fetch(`${API}/requisitos/${id}/estado`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ estado: nuevoEstado }),
      });
      if (!res.ok) throw new Error('Transición no permitida');
      await cargar();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Error');
    }
  };

  if (loading) return <div className="loading">Cargando módulo de requisitos...</div>;
  if (error) return <div className="error">Error: {error}. ¿Está el servidor en ejecución? Ejecuta: npm run dev</div>;

  return (
    <div className="panel-requisitos">
      <header className="panel-header">
        <h1>Control de Requisitos</h1>
        <p className="panel-subtitle">Módulo de gestión de requisitos del proyecto</p>
      </header>

      {indicadores && (
        <section className="seccion-indicadores">
          <IndicadoresPanel indicadores={indicadores} />
        </section>
      )}

      <section className="seccion-tabla">
        <h2>Listado de requisitos</h2>
        <TablaRequisitos
          requisitos={requisitos}
          onCambiarEstado={cambiarEstado}
          estadosSiguientes={flujoEstados}
        />
      </section>

      <section className="seccion-form">
        <FormRequisito onSubmit={agregarRequisito} />
      </section>
    </div>
  );
}
