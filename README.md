# App Gastos

App Android propia para gastos compartidos y personales (inspirada en Splitwise).
Flutter + Firebase (Auth con Google y Firestore), todo en el plan gratuito.

## Qué hace (paso 1)
- Entrar con Google (solo correos permitidos en las reglas de Firestore).
- Grupos con invitación por correo.
- Gastos con división variable: partes iguales, 100% de una persona, personal (solo mío), porcentajes o montos exactos.
- Saldo acumulado: quién le debe a quién, simplificado.
- Funciona sin conexión y sincroniza al volver la señal.

## Paso 2
- Registrar pagos para saldar ("Saldar" en la pestaña Saldos).
- Importar el CSV exportado de Splitwise (Grupo > engranaje > Importar). Reproduce el saldo exacto y no duplica si se importa dos veces.
- Exportar respaldo (ahora en Excel, menú de inicio o configuración del grupo).

## Mejoras (versión 0.3)
- Categorías nuevas (suscripciones, servicios de casa, belleza...) y categorías propias por grupo.
- Grupos personales: solo los ve su dueño; permiten ingresos y gastos, con resumen mensual de ahorro.
- Gráficos: por categoría (mes o 12 meses), gastos por mes, comparación con el mes anterior. "Mis gastos" suma solo mi parte de cada grupo.
- Excel: plantilla, carga de gastos (con validación y sin duplicados) y descarga de todo (sirve de respaldo).

## Hoja de ruta
1. Base (este paso).
2. Importar CSV de Splitwise, categorías, registrar pagos para saldar.
3. Resúmenes mensuales y por categoría, gráficos, gastos recurrentes.
4. Opcional: leer boletas.

## Seguridad
- `firestore.rules`: solo los correos de la lista pueden leer o escribir, y solo dentro de sus grupos.
- La llave de firma (`.jks`, `key.properties`) **no** está en el repo: GitHub Actions la toma de los *secrets* del repositorio.
- `google-services.json` sí está en el repo: no es secreto (identifica el proyecto Firebase); la protección real son las reglas de Firestore.
- No hay claves secretas dentro de la app.

## Compilar
Cada push a `main` compila el APK en GitHub Actions (pestaña *Actions* > última ejecución > *Artifacts*).

Secrets necesarios: `KEYSTORE_BASE64` (`base64 -w0 release.jks`), `KEY_PROPERTIES` (contenido de `key.properties`, con `storeFile=release.jks`).

## Modelo de datos
- `users/{uid}`: nombre y correo.
- `groups/{id}`: `name`, `members[]`, `memberInfo{uid:{name,email}}`, `invites[]`, `createdBy`, `currency`.
- `groups/{id}/expenses/{id}`: `description`, `amount` (entero, CLP), `paidBy`, `splits{uid:monto}`, `splitMode`, `percents`, `category`, `date`, `type`.
