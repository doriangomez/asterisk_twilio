# Prompt técnico para Codex / Asistente IA

Copia y pega este bloque para configurar la troncal:

---

Configúrame Twilio Elastic SIP Trunk con Asterisk puro PJSIP, saliente y entrante, desde cero, sin FreePBX, con archivos listos para copiar, pasos en Twilio, dialplan, firewall, pruebas y troubleshooting, usando IP ACL para la primera versión.

**Importante**: No lo configures como SIP endpoint registrado tipo softphone. Quiero trunking puro: Termination para salientes (Asterisk → Twilio → PSTN) y Origination para entrantes (PSTN → Twilio → Asterisk). Sin teoría larga; entregables prácticos listos para ejecutar. Codecs PCMU/PCMA. PJSIP identify por IPs oficiales Twilio para entrantes. Una extensión 1001 de prueba. UDP 5060, RTP no seguro, una ruta entrante, una regla saliente.

---
