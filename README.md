# YEMG RACING — Android nativo

**Tu pista. Tu máquina. Tu victoria.**

MVP Android nativo escrito en Kotlin. No utiliza Expo, Expo Go, React Native ni requiere conexión a internet para jugar.

## Funciones disponibles
- Carreras de demostración offline con puntuación, posiciones y premios simulados.
- Tres circuitos: NEON CITY, DESERT RUN y COASTLINE.
- Tres dificultades: ROOKIE, NORMAL y PRO.
- Garaje con dos autos y una moto, selección de vehículo y estadísticas.
- Mejoras de vehículos hasta nivel 5.
- Créditos YRT de demostración y premios separados.
- Historial local de carreras y guardado mediante SharedPreferences.

## Instalar para probar
GitHub → Actions → **YEMG RACING Native Android APK** → ejecución más reciente → artefacto `YEMG-RACING-native-debug-apk`.

La APK Debug se instala directamente en Android. Si el sistema lo solicita, autoriza la instalación desde esa fuente.

## Límites de esta versión
Es un MVP de carreras simuladas: todavía no incluye conducción gráfica en tiempo real, multijugador Wi-Fi, conexión CEX/DEX, wallets, pagos USDT/USDC, contratos blockchain, oráculo ni retiros. Los YRT y premios no tienen valor monetario.

No activar dinero real ni retiros antes de implementar backend autoritativo, controles antifraude y auditoría independiente.

## Tecnología
- Android nativo: Kotlin
- Android Gradle Plugin 8.7.3
- Kotlin 2.0.21
- Gradle 8.9
- Application ID: `com.yemg.racing`
- minSdk 23 / targetSdk 35
