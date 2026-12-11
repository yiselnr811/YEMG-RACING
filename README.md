# YEMG RACING

**Tu pista. Tu máquina. Tu victoria.**

Primera versión móvil de prueba con Expo / React Native. Genera una APK Android mediante GitHub Actions.

## Incluido en el MVP
- Carreras simuladas sin conexión.
- Garaje con autos y motos, estadísticas y mejoras hasta nivel 5.
- Créditos internos YRT de demostración.
- Ledger separado para créditos y premios simulados.
- Persistencia local en el dispositivo.
- Interfaz en español con diseño oscuro y acentos neón.

## Límites de seguridad
Esta APK no procesa dinero real. No conecta wallets, no acepta USDT/USDC, no habilita retiros, no incluye todavía multijugador Wi-Fi ni oráculo firmado. Los YRT de esta versión son datos de demostración sin valor monetario. Los premios simulados no son retirables.

No desplegar contratos ni habilitar depósitos/retiros hasta completar backend autoritativo, verificación on-chain, controles antifraude, pruebas de concurrencia y auditoría independiente.

## Generar APK
GitHub → Actions → **YEMG RACING Android APK**. También se ejecuta automáticamente al hacer push a `main` o `foundation/**`.

Descarga el artefacto `YEMG-RACING-debug-apk` cuando termine la ejecución. La APK Debug es para pruebas, no una publicación firmada de producción.

## Stack
Expo SDK 52 · React Native 0.76 · TypeScript · AsyncStorage · Android package `com.yemg.racing`.
