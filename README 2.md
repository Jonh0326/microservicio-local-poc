# Microservicio local POC — whitelist Snyk

Tercer repositorio independiente. Reutiliza el mismo Java 17, POM y Dockerfile del primer laboratorio para comparar resultados. No requiere repositorio central, PAT, JFrog ni ROP real. Solo ejecutar en un repositorio privado de laboratorio. La dependencia Log4j 2.14.1 es deliberadamente antigua: no publicar, desplegar ni exponer la imagen.

## Configuración

1. Crear un repositorio privado `microservicio-local-poc` y subir todo el contenido (incluidas carpetas ocultas `.github` y el archivo `.snyk`). No subir credenciales.
2. En Settings > Secrets and variables > Actions > Secrets, crear `SNYK_TOKEN` con token de la organización de laboratorio.
3. En Variables, configurar `SNYK_ORG` (ID de organización, recomendado), opcionalmente `SNYK_CLI_VERSION` (versión exacta del CLI, recomendado para repetir pruebas) y `DOCKER_BASE_IMAGE` (default `eclipse-temurin:17-jre`). El workflow usa Maven Central y CLI oficial vía npm; adaptar al binario certificado y repositorios JFrog cuando corresponda. Las acciones están fijadas por major para laboratorio, no por SHA.
4. Actions > POC - Snyk local whitelist > Run workflow. Solo ejecución manual en ramas de confianza. No ejecutar cambios de terceros no revisados con secretos.

## Primera prueba

La raíz contiene una excepción de ejemplo para `SNYK-JAVA-ORGAPACHELOGGINGLOG4J-2314720` (CVE-2021-44228, Log4j Core), vigente hasta 2026-12-30 UTC. Es un ID real, pero su presencia en el resultado depende del análisis de Snyk. No es un waiver real. Si la fecha ya pasó, ajustar solo para el laboratorio.

El workflow compila una sola vez el JAR y la imagen local. Ejecuta cuatro escaneos de comparación, sin threshold de severidad:

| Escaneo | Política |
|---|---|
| sca-baseline | `snyk test --file=pom.xml --ignore-policy` |
| sca-local | `snyk test --file=pom.xml` (detecta `.snyk` en raíz) |
| container-baseline | `snyk container test ... --policy-path=<archivo vacío>` |
| container-local | `snyk container test ... --policy-path=$PWD/.snyk` |

En Container el archivo vacío es referencia, no garantía de que todas las políticas remotas estén desactivadas. El ID Java puede no aparecer en Container, según la detección y configuración. Para probar una excepción de contenedor, elegir un ID real de `container-baseline.json`, agregarlo como otra entrada en `ignore` de `.snyk` y repetir. No cambiar código ni imagen base entre comparaciones si se puede evitar; fijar digest de imagen y versión CLI mejora reproducibilidad.

Los códigos 0 y 1 permiten continuar con consolidación; 2, 3, otros códigos o reportes ausentes invalidan evidencia. No se autoriza ninguna liberación. La comparación por ID y número de ocurrencias no demuestra por sí sola igualdad de rutas de dependencia ni causalidad; revisar JSON completos, políticas remotas y reproducibilidad.

## Escenarios

1. Excepción vigente (incluida): comprobar si el ID aparece en baseline y desaparece en local. Si no está en baseline, prueba inconclusa, revisar reportes y elegir otro ID.
2. Eliminar excepción (`ignore: {}`) y repetir. El ID debería aparecer en ambos si no hay otras políticas que lo ignoren.
3. Restaurar excepción, cambiar `expires` a `2020-01-01T00:00:00.000Z` y repetir. El ID debería reaparecer en local, sujeto a otras políticas.
4. Agregar ID de contenedor detectado en referencia y repetir.
5. (Opcional) Renombrar `.github/CODEOWNERS.example` a `CODEOWNERS`, sustituir equipos reales y fusionar a la rama base. Configurar Ruleset activo con PR, revisión obligatoria de Code Owners, descarte de aprobaciones obsoletas, sin bypass no autorizado. Probar PR que modifica `.snyk`. CODEOWNERS no impide editar una rama ni escanear una excepción no aprobada: protege el merge cuando las reglas lo exigen. Este workflow manual no es un check obligatorio por PR; para probarlo como tal, configurar el trigger y los controles de secretos apropiados.

## Evidencia

- `snyk-local-raw`: 4 JSON, códigos de salida `.exit`, metadata y copias de políticas.
- `consolidation-local-poc`: `comparison.json`, `summary.md`, `rop-payload-poc.json`.
- El Summary de GitHub muestra los conteos, los IDs ausentes (cantidad) y el resultado del ID objetivo SCA. Consultar `comparison.json` para ver IDs y ocurrencias exactos.
- El payload candidato conserva solo los reportes baseline (Container no certificado como sin filtros), con autorización `NOT_EVALUATED`. No hay API real ni despliegue; el esquema no es un contrato ROP.
- Un workflow verde significa evidencia procesada, no ausencia de vulnerabilidades ni autorización.

Documentación: https://docs.snyk.io/developer-tools/snyk-cli/commands/test ; https://docs.snyk.io/developer-tools/snyk-cli/commands/container-test ; https://security.snyk.io/vuln/SNYK-JAVA-ORGAPACHELOGGINGLOG4J-2314720
