# terraform-eks-nodegroups

Módulo Terraform aislado para la migración EKS T3 → T2. El estado remoto
actual gestiona dos managed node groups, `aws_eks_node_group.t2_1a` y
`aws_eks_node_group.t2_1b`. Esta preparación propone un tercero independiente,
`aws_eks_node_group.t2_1c`, en `us-east-1b`. El módulo solo consulta el cluster,
el role de nodos y las subnets existentes mediante data sources. No gestiona el
cluster, la red, el role, el T3 ni workloads de Kubernetes.

**Estado de decisión:** listo únicamente para revisión y versionado si el plan
continúa siendo `1 add, 0 change, 0 destroy`. Un apply sigue en **NO-GO** hasta
cerrar los prerrequisitos operativos de este documento y obtener autorización
separada.

## Ownership

- Owner formal: **pendiente / TODO**.
- Antes de versionar o ejecutar, registrar el equipo o persona responsable de
  revisar planes, operar el backend, coordinar la activación y el rollback.
- No se atribuye ownership a quien preparó estos archivos.

## Backend y estado

El bloque `backend "s3"` de `providers.tf` es la fuente de configuración. Usa un
backend S3 remoto dedicado, cifrado en reposo y S3 native locking mediante
`use_lockfile`; no usa DynamoDB. El directorio ya está inicializado contra ese
backend. Las credenciales deben venir de la cadena estándar de AWS (entorno,
perfil o role), nunca de archivos versionados ni del bloque backend.

Operación segura:

1. Confirmar acceso a la cuenta y región correctas sin imprimir credenciales.
2. Si hace falta reconstruir la caché local, ejecutar `terraform init
   -lockfile=readonly` sin `-reconfigure`, `-migrate-state` ni cambios de backend.
   Si Terraform propone migración o reconfiguración, detenerse.
3. Mantener habilitados cifrado, versionado del bucket y locking. Antes de un
   apply autorizado, confirmar que existe recuperación por versiones del objeto
   de estado. No copiar el estado crudo como "backup" al repositorio.
4. Respetar locks activos. No usar `force-unlock` de forma rutinaria; primero
   identificar al operador y confirmar que no existe una operación viva.
5. Nunca versionar estado local/remoto, variables locales ni credenciales.

## Prerrequisitos

- Terraform `>= 1.10, < 2.0` y provider AWS fijado por
  `.terraform.lock.hcl`.
- Acceso AWS de lectura para cluster, node groups, subnets, instancias y estado;
  permisos de escritura solo durante un apply autorizado.
- Cluster y node groups existentes sin drift. T2-1a y T2-1b deben permanecer en
  EKS 1.35 con el release configurado, activos y saludables.
- La subnet leída por `data.aws_subnet.private_1b` debe pertenecer exactamente a
  `us-east-1b`; no se hardcodea un subnet ID en T2-1c.
- El default regional de CPU credits para la familia T2 debe ser `standard` y
  los T2 vivos deben seguir en `standard`.
- Owner formal, revisión del diseño de aislamiento, diseño/revisión de la
  extensión M5 y autorización de apply separados.

### CPU credits

Un EKS managed node group sin launch template no permite declarar
`credit_specification`. T2-1c hereda el default regional, que en la lectura de
preparación era `standard`. Terraform **no lo fuerza**. No se añade launch
template porque crearía un segundo recurso y entraría en conflicto con
`disk_size` del node group. Si el default deja de ser `standard`, el apply es
**NO-GO**. Verificar el default inmediatamente antes del apply y verificar en la
instancia creada que `CpuCredits=standard`.

## T2-1c propuesto

- Recurso independiente, sin migrar T2-1a/T2-1b a `for_each`.
- Una subnet obtenida del data source de `us-east-1b`.
- `t2.medium`, `ON_DEMAND`, `AL2023_x86_64_STANDARD`.
- EKS 1.35 y release igual al configurado en los T2 actuales.
- Escalado `min/desired/max = 1/1/1`, disco raíz de 50 GiB y
  `max_unavailable = 1`. El recurso sin launch template solo declara el tamaño;
  los T2 vivos con el mismo patrón usan `gp3`, que debe confirmarse también en
  el volumen creado para T2-1c.
- Labels exactas de worker general: `omegaup.com/pool=workers` y
  `role=workers`. No incluye `reserved=true`, label canary ni taint canary.
- Nombre y tags siguen la convención de los T2 existentes.

## Aislamiento y activación en dos etapas

El flujo preparado crea T2-1c con el taint temporal exacto
`omegaup.com/activation=pending:NoSchedule`. Antes de crear el node group se
debe versionar, revisar y desplegar primero la toleration declarativa exacta de
`monitoring/node-exporter`. Tras confirmar el rollout, los siete DaemonSets
Linux requeridos (`aws-node`, `ebs-csi-node`, `efs-csi-node`,
`eks-pod-identity-agent`, `kube-proxy`, `fluent-bit` y `node-exporter`) pueden
ocupar el nodo aislado, mientras los workloads generales no pueden hacerlo.
Los add-ons gestionados por EKS pueden cambiar sus DaemonSets; repetir esta
comprobación inmediatamente antes del apply.

Secuencia preparada:

1. Versionar/revisar/desplegar primero la toleration de `node-exporter` y
   confirmar rollout saludable de los siete DaemonSets.
2. Versionar/revisar/aplicar por separado la creación Terraform de T2-1c
   tainted. Validar nodo `Ready`, salud, `us-east-1b`, raíz `gp3` de 50 GiB y
   CPU credits `standard`; solo los DaemonSets deben aterrizar.
3. Desplegar por separado la extensión M5 y validar objetivos **3 T2 / 41**,
   además de capacidad N-1, pods, requests, memoria, PVC y distribución por AZ.
4. De forma preferida, preubicar controladores seleccionados mientras el nodo
   sigue aislado mediante placement y tolerations explícitos en cambios
   separados. La alternativa requiere aprobación: activar capacidad neutral
   retirando el taint en un segundo cambio Terraform.
5. El plan de activación final debe mostrar `0 add, 1 change, 0 destroy` y
   retirar únicamente el taint. Validar scheduling y salud después; el retiro
   posterior de T3 35-16 es otra operación independiente.

Rollback por etapa: revertir el manifiesto de `node-exporter` solo si T2-1c aún
no depende de él; si la creación falla, mantener el taint y preparar un destroy
separado y autorizado; revertir M5 coordinadamente si no se alcanza 3/41; retirar
placement/tolerations de controladores si falla la preubicación; si falla la
activación, restaurar el taint mediante un plan revisado antes de retirar
capacidad. Nunca usar `state rm`.

## Workflow seguro

```bash
terraform fmt -check -recursive
terraform validate
terraform plan -input=false -lock=false -refresh=true -detailed-exitcode -no-color
```

No usar `-out` para esta revisión. Capturar y revisar el plan de forma privada.
El único resultado aceptable es exit code 2 y exactamente:

- create: `aws_eks_node_group.t2_1c`;
- `1 add, 0 change, 0 destroy`;
- ninguna acción sobre T2-1a, T2-1b, providers o backend.

Cualquier diferencia, warning material o drift implica detenerse. No usar
`ignore_changes`, `refresh=false` ni cambios de lifecycle para ocultarla. Un
apply requiere revisión del plan, preflight operativo y autorización explícita
separada. Nunca ejecutar `apply` a partir de un plan no revisado.

## Versionado e higiene

El directorio estaba excluido por una regla local en `.git/info/exclude`; esa
única regla se retiró para esta preparación. Los archivos aprobados se añaden
explícitamente y los artefactos locales permanecen protegidos por este
`.gitignore`.

| Clasificación | Archivos |
|---|---|
| Deben versionarse | fuentes `*.tf`, `README.md`, `.terraform.lock.hcl`, `.gitignore` y ejemplos sanitizados como `terraform.tfvars.example` si fueran necesarios |
| Nunca versionar | `.terraform/`, `*.tfstate*`, `*.tfplan*`, crash logs, `terraform.tfvars`, `*.auto.tfvars`, overrides y archivos de backend/credenciales con valores locales o sensibles |

No se necesita un archivo de variables de ejemplo: la configuración actual ya
documenta sus inputs y un ejemplo añadiría duplicación.

## Recuperación local

Si se pierde el directorio local, reconstruirlo desde la fuente versionada,
restaurar el acceso mediante la cadena estándar de AWS, inicializar sin migrar
el backend y comparar `terraform state pull`/`terraform plan` en memoria. No
copiar estado crudo al repositorio ni intentar reconstruir recursos con
`state rm`, importaciones improvisadas o edición manual del estado. Si fuente y
estado no corresponden, detenerse y revisar el historial/versionado remoto.

## Rollback

**Antes de placement productivo:** mantener el nodo aislado con el mecanismo
aprobado. Si falla salud, disco, créditos o DaemonSets, no activarlo. La retirada
del node group solo puede hacerse con un cambio Terraform separado, plan
revisado y autorización de destroy.

**Después de placement productivo:** primero mover y verificar workloads y PVC,
restaurar capacidad N-1, y revertir M5 a sus objetivos anteriores de forma
coordinada. Después preparar un plan Terraform que destruya únicamente T2-1c.
Nunca usar `terraform state rm`; dejaría infraestructura huérfana.

## Dependencias y operaciones separadas

- Ingress/ACME y DNS son independientes de T2-1c. No combinarlos con este apply.
- El retiro del candidato T3 35-16 ocurre después de validar T2-1c y la capacidad
  N-1. No combinar creación y retiro en una sola operación.
- M5 no se modifica desde este módulo. Su extensión 3T2/41 debe tener diseño,
  revisión y despliegue propios antes de activar el nodo neutral.
- No modificar cluster, workloads, monitores ni baselines como efecto lateral de
  este módulo.
