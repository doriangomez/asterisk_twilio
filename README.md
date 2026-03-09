# Módulo de Control de Requisitos

Módulo funcional de control de requisitos para proyectos.

## Características

- **Estados con flujo**: borrador → definido → en_revision → aprobado → entregado (rechazado puede volver a en_revision)
- **Cumplimiento automático**: `cumplimiento = (aprobados + entregados) / total * 100`
- **Tabla completa**: Nombre, Versión, Entrega, Estado, Descripción, Reprocesos
- **Indicadores reales**: Total, Aprobados, En revisión, Rechazados, Pendientes, Cumplimiento %
- **Reprocesos**: Se incrementa cada vez que un requisito vuelve a "en_revision"
- **Auditoría**: Los cambios de estado se registran en `requisito_auditoria`
- **Badges de estado**: 🟡 En revisión, 🟢 Aprobado, 🔴 Rechazado, 🔵 Entregado

## Uso

```bash
npm install
npm run db:init   # Inicializa la base de datos con datos de ejemplo
npm run dev       # Inicia API (puerto 3001) + frontend (puerto 5173)
```

Abre http://localhost:5173

## Estructura

- `server/` - API Express + SQLite
- `src/` - Frontend React + TypeScript
- `server/db/schema.sql` - Esquema de base de datos
