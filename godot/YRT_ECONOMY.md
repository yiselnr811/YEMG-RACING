# YRT — economía local (fase 1)

Esta fase incorpora una billetera local de YRT para Godot 4.4.

## Reglas
- YRT es una unidad virtual de juego, sin valor monetario.
- Sin compras, retiros, transferencias externas, blockchain ni apuestas.
- El saldo no puede ser negativo.
- Cada operación exige un identificador de origen único; esto bloquea la repetición accidental de una misma recompensa o gasto.
- Se conserva un historial local limitado a 60 movimientos.
- Se entrega un bono inicial único de 100 YRT en la primera instalación/perfil.

## API
YRTWallet.load_wallet(), earn(amount, reason, source_id), spend(amount, reason, source_id), get_recent_transactions(limit).

Los identificadores de origen deben ser deterministas para cada evento, por ejemplo race:<uuid>:reward o garage:<vehicle_id>:engine_upgrade:<level>. Nunca usar un identificador aleatorio para intentar validar una recompensa ya procesada.

## Límite de seguridad
La billetera es local y manipulable por el propietario del dispositivo. No sirve para custodiar valor real, premios canjeables ni competiciones con dinero. Antes de habilitar activos transferibles se necesitaría un backend autoritativo, autenticación, validación de resultados y auditoría.
