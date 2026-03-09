import express from 'express';
import cors from 'cors';
import { db, getRequisitos, getRequisito, crearRequisito, actualizarRequisito, cambiarEstado, getIndicadores, FLUJO_ESTADOS } from './db/index.js';

const app = express();
app.use(cors());
app.use(express.json());

const PROYECTO_ID = 1;

app.get('/api/requisitos', (_req, res) => {
  try {
    const requisitos = getRequisitos(PROYECTO_ID);
    const indicadores = getIndicadores(PROYECTO_ID);
    res.json({ requisitos, indicadores });
  } catch (e) {
    console.error(e);
    res.status(500).json({ error: 'Error al obtener requisitos' });
  }
});

app.get('/api/requisitos/:id', (req, res) => {
  const req_ = getRequisito(Number(req.params.id));
  if (!req_) return res.status(404).json({ error: 'Requisito no encontrado' });
  res.json(req_);
});

app.post('/api/requisitos', (req, res) => {
  try {
    const { nombre, version, entrega, descripcion } = req.body;
    if (!nombre) return res.status(400).json({ error: 'Nombre requerido' });
    const requisito = crearRequisito({
      proyecto_id: PROYECTO_ID,
      nombre,
      version: version || '1.0',
      entrega: entrega || null,
      estado: 'borrador',
      descripcion: descripcion || null,
    });
    res.status(201).json(requisito);
  } catch (e) {
    console.error(e);
    res.status(500).json({ error: 'Error al crear requisito' });
  }
});

app.put('/api/requisitos/:id', (req, res) => {
  const id = Number(req.params.id);
  const { nombre, version, entrega, estado, descripcion } = req.body;
  const actual = getRequisito(id);
  if (!actual) return res.status(404).json({ error: 'Requisito no encontrado' });

  if (estado && estado !== actual.estado) {
    const permitidos = FLUJO_ESTADOS[actual.estado];
    if (!permitidos.includes(estado)) {
      return res.status(400).json({ error: `Transición no permitida: ${actual.estado} → ${estado}` });
    }
  }

  const requisito = actualizarRequisito(id, { nombre, version, entrega, estado, descripcion });
  res.json(requisito);
});

app.post('/api/requisitos/:id/estado', (req, res) => {
  const id = Number(req.params.id);
  const { estado } = req.body;
  if (!estado) return res.status(400).json({ error: 'Estado requerido' });
  const requisito = cambiarEstado(id, estado);
  if (!requisito) return res.status(400).json({ error: 'Transición de estado no permitida' });
  res.json(requisito);
});

app.get('/api/flujo-estados', (_req, res) => {
  res.json(FLUJO_ESTADOS);
});

export default app;

const PORT = 3001;
app.listen(PORT, () => {
  console.log(`API requisitos en http://localhost:${PORT}`);
});
