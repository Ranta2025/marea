# Marea

App de Android para seguir el ciclo menstrual. Todo lo anotado se queda en el teléfono: no hay cuenta ni servidor.

[Descargar la última versión](https://github.com/Ranta2025/marea/releases/latest)

- **Próxima fecha** calculada con los ciclos anotados, con el rango de días en que puede llegar y su margen de error real.
- **Avisos** al menos dos días antes, y con más margen si los ciclos varían. Por defecto no mencionan el período.
- **Calendario, síntomas, ánimo y notas**, con los patrones que se repiten.
- **Pastillas y tratamientos**: a una hora fija, con o sin semana de descanso, o cada ciertas horas. Avisa a la hora exacta y se marca desde la notificación.
- **Widget** con los días que faltan, la fecha, el rango y la próxima pastilla.
- **Resumen en PDF** para la consulta médica, sin el ánimo ni las notas.
- **Seis paletas**: Cielo, Lavanda, Durazno, Menta, Rosa y Noche.
- **Opcional**, y apagado al empezar: colores oscuros con horario propio, aviso de los síntomas que se repiten, cuenta de toallas y tampones, consejos con su fuente médica y registro de relaciones.
- **Copias de seguridad** cifradas con contraseña.
- **Actualizaciones** desde Ajustes. Es lo único que usa internet.

Las fechas son estimaciones. No sirven como método anticonceptivo ni sustituyen una consulta médica.

## Cómo calcula

Es una media ponderada: los ciclos recientes pesan más, los atípicos menos, y la duración habitual que indica la persona suple el historial que falta. Un hueco del doble de lo normal se deja fuera hasta que ella confirme si faltó anotar un período. El código está en `lib/domain/cycle_predictor.dart`.

En 2.000 historiales simulados, con uno de cada doce períodos sin anotar, falla 1,7 días de media frente a 3,2 del promedio simple. La prueba es `test/domain/cycle_predictor_test.dart`.

## Desarrollo

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

| Carpeta | Contenido |
| --- | --- |
| `lib/domain` | Reglas: predicción, estado del ciclo, patrones y avisos |
| `lib/data` | Archivo local, copias cifradas y dosis marcadas desde los avisos |
| `lib/services` | Notificaciones, widget y actualizador |
| `lib/state` | Estado de la app |
| `lib/ui` | Pantallas y paletas |
| `design/inicio` | Propuestas de diseño; se eligió «Orilla» |

## Publicar una versión

1. Sube `version:` en `pubspec.yaml`. El número tras el `+` siempre debe crecer.
2. Haz commit y push.
3. Ejecuta `tool/release.sh "Qué cambió"`.

Hacen falta `android/key.properties`, `JAVA_HOME` y `gh` con la sesión iniciada. Los teléfonos solo aceptan actualizaciones firmadas con la misma clave: si se pierde, no hay forma de actualizar.
